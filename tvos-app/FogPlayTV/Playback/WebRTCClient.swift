#if canImport(WebRTC)
import Foundation
import UIKit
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
/// Сигнатуры делегатов сверены с ObjC-заголовками GoogleWebRTC
/// (`RTCPeerConnection.h`, `RTCDataChannel.h`, `RTCMTLVideoView.h`) и с
/// реальным Swift-кодом, который компилируется против той же сборки
/// (livekit/client-sdk-swift): clang-импортёр убирает «лишние» слова из
/// селекторов, поэтому `didChangeIceConnectionState:` приходит как
/// `peerConnection(_:didChange:)`, а `didGenerateIceCandidate:` — как
/// `peerConnection(_:didGenerate:)`.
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
        AppLogger.shared.info("rtc: configure (\(iceServers.count) ICE servers, policy=\(iceTransportPolicy == .relay ? "relay" : "all"))", category: LogCategory.rtc)
        let configuration = RTCConfiguration()
        // RTCIceServer: initWithURLStrings:username:credential: →
        // Swift init(urlStrings:username:credential:).
        configuration.iceServers = iceServers.map { server in
            RTCIceServer(
                urlStrings: server.urls,
                username: server.username ?? "",
                credential: server.credential ?? ""
            )
        }
        configuration.iceTransportPolicy = (iceTransportPolicy == .relay) ? .relay : .all
        configuration.sdpSemantics = .unifiedPlan

        // peerConnectionWithConfiguration:constraints:delegate: →
        // peerConnection(with:constraints:delegate:).
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection = factory.peerConnection(with: configuration,
                                                constraints: constraints,
                                                delegate: self)
    }

    public func setRemoteDescription(_ sdp: String) {
        AppLogger.shared.info("rtc: setRemoteDescription (offer, \(sdp.count) chars)", category: LogCategory.rtc)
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
            AppLogger.shared.info("rtc: remote offer applied, creating answer", category: LogCategory.rtc)
            // Кандидаты, пришедшие раньше offer, применяем сейчас.
            let buffered = self.pendingCandidates
            self.pendingCandidates.removeAll()
            for candidate in buffered {
                self.peerConnection?.add(candidate) { _ in }
            }
            self.createAnswer()
        }
    }

    public func addRemoteCandidate(_ candidate: RemoteIceCandidate) {
        let iceCandidate = RTCIceCandidate(
            sdp: candidate.sdp,
            sdpMLineIndex: Int32(candidate.sdpMLineIndex),
            sdpMid: candidate.sdpMid ?? ""
        )

        if remoteDescriptionSet {
            peerConnection?.add(iceCandidate) { _ in }
        } else {
            pendingCandidates.append(iceCandidate)
        }
    }

    public func setLocalDescription(_ sdp: String) {
        guard let peerConnection = peerConnection else { return }
        // Ядро уже промангило SDP; здесь только применяем его как answer.
        let description = RTCSessionDescription(type: .answer, sdp: sdp)
        peerConnection.setLocalDescription(description) { [weak self] error in
            if let error = error {
                self?.notify(error: error)
            } else {
                AppLogger.shared.info("rtc: local answer applied", category: LogCategory.rtc)
            }
        }
    }

    public func sendData(_ text: String) {
        guard let dataChannel = dataChannel else { return }
        dataChannel.sendData(RTCDataBuffer(data: Data(text.utf8), isBinary: false))
    }

    public func close() {
        AppLogger.shared.info("rtc: close", category: LogCategory.rtc)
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
        // answerForConstraints:completionHandler: → answer(for:completionHandler:).
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection.answer(for: constraints) { [weak self] sdp, error in
            guard let self = self else { return }
            if let error = error {
                self.notify(error: error)
                return
            }
            guard let sdp = sdp else { return }
            AppLogger.shared.info("rtc: answer created (\(sdp.sdp.count) chars)", category: LogCategory.rtc)
            DispatchQueue.main.async {
                self.delegate?.rtcClient(self, didCreateLocalDescription: sdp.sdp)
            }
        }
    }

    private func notify(error: Error) {
        AppLogger.shared.error("rtc error: \(error)", category: LogCategory.rtc)
        DispatchQueue.main.async {
            self.delegate?.rtcClient(self, didFailWithError: error)
        }
    }
}

// MARK: - RTCPeerConnectionDelegate

extension WebRTCClient: RTCPeerConnectionDelegate {

    // Обязательные методы протокола (RTCPeerConnection.h). Те, что не нужны
    // для стриминга, оставлены пустыми: они должны быть реализованы, иначе
    // класс не соответствует протоколу.

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didChange stateChanged: RTCSignalingState) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didAdd stream: RTCMediaStream) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didRemove stream: RTCMediaStream) {}

    public func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didChange newState: RTCIceConnectionState) {
        AppLogger.shared.debug("rtc: ICE state → \(newState)", category: LogCategory.rtc)
        DispatchQueue.main.async {
            switch newState {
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
                               didChange newState: RTCIceGatheringState) {}

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didGenerate candidate: RTCIceCandidate) {
        AppLogger.shared.debug("rtc: ICE candidate generated", category: LogCategory.rtc)
        DispatchQueue.main.async {
            self.delegate?.rtcClient(self, didGenerateLocalCandidate: RemoteIceCandidate(
                sdp: candidate.sdp,
                sdpMLineIndex: Int(candidate.sdpMLineIndex),
                sdpMid: candidate.sdpMid
            ))
        }
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didRemove candidates: [RTCIceCandidate]) {}

    /// Сервер открывает data channel для ввода (`lh/z.java`).
    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didOpen dataChannel: RTCDataChannel) {
        AppLogger.shared.info("rtc: data channel opened (label=\(dataChannel.label))", category: LogCategory.rtc)
        self.dataChannel = dataChannel
        dataChannel.delegate = self
    }

    // MARK: - Необязательные методы протокола

    /// Unified Plan: входящее видео приходит как rtpReceiver.
    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didAdd rtpReceiver: RTCRtpReceiver,
                               streams: [RTCMediaStream]) {
        guard let track = rtpReceiver.track as? RTCVideoTrack else { return }
        remoteVideoTrack = track
        AppLogger.shared.info("rtc: remote video track received, view attached=\(videoView != nil)", category: LogCategory.rtc)
        if let view = videoView {
            track.add(view)
        }
    }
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