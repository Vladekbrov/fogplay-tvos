#if canImport(WebRTC)
import Foundation
import WebRTC
import FogPlayCore

/// Реальный WebRTC-адаптер (GoogleWebRTC) — реализация протокола `RTCClient`
/// из `FogPlayCore`.
///
/// Поток данных полностью повторяет Android-клиент (`lh/z.java`, `lh/v.java`):
/// сервер присылает offer → мы создаём answer → ядро (`FogPlayCore`) мангит SDP
/// и отправляет `answer`/`ice_candidate` по STOMP. Адаптер только отдаёт SDP
/// и кандидатов наружу, не зная о сигналинге.
///
/// ВАЖНО: файл компилируется только при подключённом xcframework GoogleWebRTC
/// (см. README). Подписи делегатов соответствуют публичному API GoogleWebRTC;
/// при другой версии фреймворка могут потребоваться правки имён методов.
public final class WebRTCClient: NSObject, RTCClient, DataChannelSink, VideoRenderTarget {

    public weak var delegate: RTCClientDelegate?
    public var onDataMessage: ((String) -> Void)?

    private let factory = RTCPeerConnectionFactory()
    private var peerConnection: RTCPeerConnection?
    private var dataChannel: RTCDataChannel?
    private var remoteVideoTrack: RTCVideoTrack?
    private var videoView: RTCMTLVideoView?
    private var pendingCandidates: [RTCIceCandidate] = []
    private var remoteDescriptionSet = false

    public override init() {
        super.init()
    }

    // MARK: - RTCClient

    public func configure(iceServers: [IceServer], iceTransportPolicy: IceTransportPolicy) {
        let configuration = RTCConfiguration()
        configuration.iceServers = iceServers.map { server in
            RTCIceServer(
                urlStrings: server.urls,
                username: server.username ?? "",
                credential: server.credential ?? ""
            )
        }
        configuration.iceTransportPolicy = (iceTransportPolicy == .relay) ? .relay : .all
        configuration.sdpSemantics = .unifiedPlan

        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection = factory.peerConnection(with: configuration,
                                                constraints: constraints,
                                                delegate: self)
    }

    public func setRemoteDescription(_ sdp: String) {
        guard let peerConnection = peerConnection else { return }
        // Сервер всегда присылает offer (`lh/c0.java`).
        let description = RTCSessionDescription(type: .offer, sdp: sdp)
        peerConnection.setRemoteDescription(description) { [weak self] error in
            guard let self = self else { return }
            if let error = error {
                self.notify(error: error)
                return
            }
            self.remoteDescriptionSet = true
            // Кандидаты, пришедшие раньше offer, применяем теперь.
            let buffered = self.pendingCandidates
            self.pendingCandidates.removeAll()
            for candidate in buffered {
                self.peerConnection?.add(candidate)
            }
            self.createAnswer()
        }
    }

    public func addRemoteCandidate(_ candidate: RemoteIceCandidate) {
        guard let iceCandidate = RTCIceCandidate(
            sdp: candidate.sdp,
            sdpMLineIndex: Int32(candidate.sdpMLineIndex),
            sdpMid: candidate.sdpMid
        ) else { return }

        if remoteDescriptionSet {
            peerConnection?.add(iceCandidate)
        } else {
            pendingCandidates.append(iceCandidate)
        }
    }

    public func setLocalDescription(_ sdp: String) {
        guard let peerConnection = peerConnection else { return }
        // Ядро уже промангило SDP; здесь только применяем его как answer.
        let description = RTCSessionDescription(type: .answer, sdp: sdp)
        peerConnection.setLocalDescription(description) { [weak self] error in
            if let error = error { self?.notify(error: error) }
        }
    }

    public func sendData(_ text: String) {
        guard let dataChannel = dataChannel else { return }
        dataChannel.sendData(RTCDataBuffer(data: Data(text.utf8), isBinary: false))
    }

    public func close() {
        dataChannel?.close()
        dataChannel = nil
        peerConnection?.close()
        peerConnection = nil
        remoteVideoTrack = nil
        pendingCandidates.removeAll()
        remoteDescriptionSet = false
    }

    // MARK: - VideoRenderTarget

    public func attachVideoView(_ view: UIView) {
        videoView = view as? RTCMTLVideoView
        if let view = videoView, let track = remoteVideoTrack {
            track.add(view)
        }
    }

    // MARK: - Private

    private func createAnswer() {
        guard let peerConnection = peerConnection else { return }
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection.answer(for: constraints) { [weak self] sdp, error in
            guard let self = self else { return }
            if let error = error {
                self.notify(error: error)
                return
            }
            guard let sdp = sdp else { return }
            DispatchQueue.main.async {
                self.delegate?.rtcClient(self, didCreateLocalDescription: sdp.sdp)
            }
        }
    }

    private func notify(error: Error) {
        DispatchQueue.main.async {
            self.delegate?.rtcClient(self, didFailWithError: error)
        }
    }
}

// MARK: - RTCPeerConnectionDelegate

extension WebRTCClient: RTCPeerConnectionDelegate {

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange state: RTCIceConnectionState) {
        DispatchQueue.main.async {
            switch state {
            case .connected, .completed:
                self.delegate?.rtcClient(self, didChangeState: .connected)
            case .disconnected:
                self.delegate?.rtcClient(self, didChangeState: .disconnected)
            case .failed:
                self.delegate?.rtcClient(self, didChangeState: .failed)
            case .closed:
                self.delegate?.rtcClient(self, didChangeState: .closed)
            case .new, .checking, .count:
                self.delegate?.rtcClient(self, didChangeState: .connecting)
            @unknown default:
                break
            }
        }
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didGenerate candidate: RTCIceCandidate) {
        DispatchQueue.main.async {
            self.delegate?.rtcClient(self, didGenerateLocalCandidate: RemoteIceCandidate(
                sdp: candidate.sdp,
                sdpMLineIndex: Int(candidate.sdpMLineIndex),
                sdpMid: candidate.sdpMid
            ))
        }
    }

    /// Сервер открывает data channel для ввода (`lh/z.java`).
    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didOpen dataChannel: RTCDataChannel) {
        self.dataChannel = dataChannel
        dataChannel.delegate = self
    }

    /// Unified Plan: входящее видео приходит как rtpReceiver.
    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didAdd rtpReceiver: RTCRtpReceiver,
                               streams: [RTCMediaStream]) {
        guard let track = rtpReceiver.track as? RTCVideoTrack else { return }
        remoteVideoTrack = track
        if let view = videoView {
            track.add(view)
        }
    }

    // Остальные методы RTCPeerConnectionDelegate в этой версии не нужны;
    // при необходимости (change-сигналинг, ICE gathering state) добавляются
    // как no-op — реализация протокола остаётся полной.
}

// MARK: - RTCDataChannelDelegate

extension WebRTCClient: RTCDataChannelDelegate {

    public func dataChannel(_ dataChannel: RTCDataChannel,
                            didReceiveMessageWith buffer: RTCDataBuffer) {
        let text = String(decoding: buffer.data, as: UTF8.self)
        DispatchQueue.main.async {
            self.delegate?.rtcClient(self, didReceiveDataMessage: text)
            self.onDataMessage?(text)
        }
    }

    public func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {}
}

#endif