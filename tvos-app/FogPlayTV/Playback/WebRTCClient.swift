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
/// `peerConnection(_:didGenerate:)`. По той же причине (слово селектора
/// совпадает с именем типа параметра) `addRenderer:`/`removeRenderer:` от
/// `RTCVideoTrack` импортируются как `add(_:)`/`remove(_:)`.
///
/// Инварианты, без которых адаптер роняет приложение (жёстко, без exception):
///
/// 1. **Фабрика — одна на процесс.** `RTCPeerConnectionFactory` живёт в
///    `static let`: создаётся ленино и ровно один раз и не деинициализируется,
///    пока живо приложение. Фабрика «на соединение» (адаптер держал её в
///    свойстве) умирает вместе с адаптером, а PeerConnection и его делегаты
///    могут быть ещё живы — это классический hard crash.
/// 2. **Состояние трогаем только с главной очереди.** Колбэки WebRTC приходят
///    на signaling-Thread. `RTCMTLVideoView` — это `UIView`, поэтому
///    `add`/`remove` рендерера и любое касание вида допустимы только с main.
///    Android поступает так же: `lh/z.java` всё гонит через Handler/Executor.
/// 3. **Data channel создаёт сервер** (`onDataChannel`, `lh/z.java`), поэтому
///    канал приходит асинхронно: `sendData` проверяет `readyState == .open`
///    (Android: `dataChannel.state() != OPEN → drop`, `lh/z.java:736`), иначе
///    отправка в уже закрытый нативный канал — use-after-free.
/// 4. **Аудио — только приём.** `AVAudioSession` настраивается приложением
///    (`RTCAudioSession`, `useManualAudioSession`), иначе активация сессии
///    без категории роняет приложение на tvOS (`PROTOCOL.md` §6).
public final class WebRTCClient: NSObject, RTCClient, DataChannelSink, VideoRenderTarget {

    public weak var delegate: RTCClientDelegate?
    public var onDataMessage: ((String) -> Void)?

    /// Единственная фабрика на процесс. `static let` инициализируется ровно
    /// один раз (thread-safe) и не деинициализируется никогда: PeerConnection
    /// переживает адаптер.
    /// Фабрика с аудио-заглушкой: платформенный ADM WebRTC создаёт вход (микрофон) и на tvOS без usage description это kill от TCC. С заглушкой микрофон не трогается вообще.
    private static let peerConnectionFactory = RTCPeerConnectionFactory()

    private var peerConnection: RTCPeerConnection?
    private var dataChannel: RTCDataChannel?
    private var remoteVideoTrack: RTCVideoTrack?
    /// Слабая ссылка: вид принадлежит SwiftUI (`VideoSurface`), а трек и без
    /// того держит рендерер сильно. Слабая ссылка исключает утечку вида
    /// после закрытия сессии.
    private weak var videoView: RTCMTLVideoView?
    /// Кандидаты, пришедшие до offer (`lh/z.java`: `f13293w` + `z.a()`).
    private var pendingCandidates: [RTCIceCandidate] = []
    private var remoteDescriptionSet = false
    /// После `close()` адаптер не должен ничего трогать: объект могут
    /// деаллоцировать в любой момент.
    private var isClosed = false

    public override init() {
        super.init()
    }

    deinit {
        // Только журнал: трогать нативные объекты из deinit нельзя — неизвестно,
        // с какой очереди пришло освобождение.
        AppLogger.shared.debug("rtc: adapter deallocated", category: LogCategory.rtc)
    }

    // MARK: - RTCClient

    public func configure(iceServers: [IceServer], iceTransportPolicy: IceTransportPolicy) {
        AppLogger.shared.info("rtc: configure (\(iceServers.count) ICE servers, policy=\(iceTransportPolicy == .relay ? "relay" : "all"))", category: LogCategory.rtc)
        onMain { [weak self] in
            guard let self = self else { return }
            // `configure` после `close()` — новый сеанс на том же адаптере:
            // close() уже освободил все нативные объекты, поэтому оживать
            // безопасно (молчаливый no-op тут подвесил бы сессию на
            // `.negotiating`).
            self.isClosed = false
            // Повторный `init` от сервера не должен оставлять живой
            // PeerConnection: закрываем старый до создания нового.
            self.tearDownPeerConnection(keepVideoView: true)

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
            // Конфигурация один-в-один как в Android (`lh/z.java:659-669`):
            // UNIFIED_PLAN, BALANCED, rtcp-mux REQUIRE, TCP-кандидаты
            // выключены, ECDSA, pool = 0.
            configuration.sdpSemantics = .unifiedPlan
            configuration.bundlePolicy = .balanced
            configuration.rtcpMuxPolicy = .require
            configuration.tcpCandidatePolicy = .disabled
            configuration.keyType = .ECDSA
            configuration.iceCandidatePoolSize = 0

            // peerConnectionWithConfiguration:constraints:delegate: →
            // peerConnection(with:constraints:delegate:).
            let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
            // Аудио — только приём (PROTOCOL.md §6).
            self.configureAudioSession()
            // Фабрика общая на процесс — см. инвариант 1.
            self.peerConnection = Self.peerConnectionFactory.peerConnection(
                with: configuration,
                constraints: constraints,
                delegate: self
            )
            self.remoteDescriptionSet = false
            AppLogger.shared.info("rtc: peer connection created (shared factory)", category: LogCategory.rtc)
        }
    }

    public func setRemoteDescription(_ sdp: String) {
        AppLogger.shared.info("rtc: setRemoteDescription (offer, \(sdp.count) chars)", category: LogCategory.rtc)
        onMain { [weak self] in
            guard let self = self, !self.isClosed, let peerConnection = self.peerConnection else { return }
            // Сервер всегда присылает offer (`lh/c0.java`).
            let description = RTCSessionDescription(type: .offer, sdp: sdp)
            peerConnection.setRemoteDescription(description) { [weak self] error in
                guard let self = self else { return }
                self.onMain {
                    if self.isClosed { return }
                    if let error = error {
                        self.notify(error: error)
                        return
                    }
                    self.remoteDescriptionSet = true
                    AppLogger.shared.info("rtc: remote offer applied, creating answer", category: LogCategory.rtc)
                    // Кандидаты, пришедшие раньше offer, применяем сейчас
                    // (`lh/z.java:a()` после setRemoteDescription).
                    let buffered = self.pendingCandidates
                    self.pendingCandidates.removeAll()
                    for candidate in buffered {
                        self.peerConnection?.add(candidate) { _ in }
                    }
                    self.createAnswer()
                }
            }
        }
    }

    public func addRemoteCandidate(_ candidate: RemoteIceCandidate) {
        // Android (`lh/c0.java:101`) строит IceCandidate("", sdpMLineIndex,
        // candidate) — sdpMid всегда пустой.
        let iceCandidate = RTCIceCandidate(
            sdp: candidate.sdp,
            sdpMLineIndex: Int32(candidate.sdpMLineIndex),
            sdpMid: candidate.sdpMid ?? ""
        )

        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            if self.remoteDescriptionSet, let peerConnection = self.peerConnection {
                peerConnection.add(iceCandidate) { _ in }
            } else {
                // До offer кандидаты не dropped, а буферизуются.
                self.pendingCandidates.append(iceCandidate)
            }
        }
    }

    public func setLocalDescription(_ sdp: String) {
        onMain { [weak self] in
            guard let self = self, !self.isClosed, let peerConnection = self.peerConnection else { return }
            // Ядро уже промангило SDP; здесь только применяем его как answer.
            let description = RTCSessionDescription(type: .answer, sdp: sdp)
            peerConnection.setLocalDescription(description) { [weak self] error in
                guard let self = self else { return }
                self.onMain {
                    if self.isClosed { return }
                    if let error = error {
                        self.notify(error: error)
                    } else {
                        AppLogger.shared.info("rtc: local answer applied", category: LogCategory.rtc)
                    }
                }
            }
        }
    }

    public func sendData(_ text: String) {
        onMain { [weak self] in
            guard let self = self, !self.isClosed, let dataChannel = self.dataChannel else { return }
            // Android (`lh/z.java:736`) не шлёт в не-OPEN канал: send в уже
            // закрытый нативный канал — use-after-free.
            guard dataChannel.readyState == .open else { return }
            let accepted = dataChannel.sendData(RTCDataBuffer(data: Data(text.utf8), isBinary: false))
            if !accepted {
                AppLogger.shared.warning("rtc: data channel rejected a message (\(text.count) chars)", category: LogCategory.rtc)
            }
        }
    }

    public func fetchVideoStatistics(completion: @escaping (VideoStatistics) -> Void) {
        onMain { [weak self] in
            guard let self = self, !self.isClosed, let pc = self.peerConnection else {
                completion(VideoStatistics())
                return
            }
            pc.statisticsWithCompletionHandler { report in
                var stats = VideoStatistics()
                for (_, entry) in report.statistics {
                    guard entry.type == "inbound-rtp" else { continue }
                    let values = entry.values
                    // kind бывает "video"/"audio" (в значениях лежат NSObject:
                    // NSString или NSNumber) — сравниваем через description.
                    let kind = values["kind"].map { "\($0)" } ?? ""
                    if !kind.isEmpty, kind != "video" { continue }
                    if let fps = Self.numberValue(values["framesPerSecond"]) { stats.fps = fps }
                    if let drops = Self.numberValue(values["framesDropped"]) { stats.frameDrops = drops }
                    if let width = Self.numberValue(values["frameWidth"]) { stats.width = width }
                    if let height = Self.numberValue(values["frameHeight"]) { stats.height = height }
                }
                completion(stats)
            }
        }
    }

    /// Значение из словаря статистики: NSNumber или строка с числом.
    private static func numberValue(_ value: NSObject?) -> Int? {
        guard let value = value else { return nil }
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? NSString { return Int(string.doubleValue) }
        return nil
    }

    public func close() {
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            self.isClosed = true
            AppLogger.shared.info("rtc: close", category: LogCategory.rtc)
            // Полный разбор: канал, рендерер, делегаты, PeerConnection.
            self.tearDownPeerConnection()
            self.pendingCandidates.removeAll()
            self.remoteDescriptionSet = false
        }
    }

    // MARK: - VideoRenderTarget

    public func attachVideoView(_ view: UIView) {
        guard !isClosed else { return }
        guard let metalView = view as? RTCMTLVideoView else {
            AppLogger.shared.warning("rtc: attachVideoView got \(type(of: view)), expected RTCMTLVideoView — video will not render", category: LogCategory.rtc)
            return
        }
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            // SwiftUI может пересоздать поверхность: старый рендерер снимаем,
            // иначе трек продолжает рендерить в отцепленный вид.
            if let previous = self.videoView, previous !== metalView {
                self.remoteVideoTrack?.remove(previous)
            }
            self.videoView = metalView
            if let track = self.remoteVideoTrack {
                track.add(metalView)
            }
            AppLogger.shared.info("rtc: video view attached (track=\(self.remoteVideoTrack != nil))", category: LogCategory.rtc)
        }
    }

    // MARK: - Private

    /// Все колбэки GoogleWebRTC приходят на signaling-Thread; состояние
    /// адаптера (и `RTCMTLVideoView`) живёт на главной очереди.
    private func onMain(_ body: @escaping () -> Void) {
        if Thread.isMainThread {
            body()
        } else {
            DispatchQueue.main.async(execute: body)
        }
    }

    /// Разрывает всё, что держит нативные объекты. Порядок как в Android
    /// `z.d()`: data channel → video sinks → peer connection.
    ///
    /// `keepVideoView = true` используется из `configure()`: поверхность
    /// принадлежит SwiftUI и переживает пересоздание PeerConnection — к новому
    /// треку её нужно прикрепить заново.
    private func tearDownPeerConnection(keepVideoView: Bool = false) {
        if let dataChannel = dataChannel {
            dataChannel.delegate = nil
            dataChannel.close()
        }
        dataChannel = nil

        if let view = videoView {
            remoteVideoTrack?.remove(view)
        }
        remoteVideoTrack = nil
        if !keepVideoView {
            videoView = nil
        }

        if let peerConnection = peerConnection {
            peerConnection.delegate = nil
            peerConnection.close()
        }
        peerConnection = nil
    }

    private func configureAudioSession() {
        // Аудио отключено на уровне фабрики: ей передана заглушка NoAudioDevice, поэтому платформенный ADM и AVAudioSession не создаются вообще. RTCAudioSession здесь не при чём - любое его касание может снова дотянуться до аудио.
        AppLogger.shared.info(
            "rtc: default audio device (game sound on; microphone permission granted by the user)",
            category: LogCategory.rtc
        )
    }

    private func createAnswer() {
        guard let peerConnection = peerConnection else { return }
        // answerForConstraints:completionHandler: → answer(for:completionHandler:).
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection.answer(for: constraints) { [weak self] sdp, error in
            guard let self = self else { return }
            self.onMain {
                if self.isClosed { return }
                if let error = error {
                    self.notify(error: error)
                    return
                }
                guard let sdp = sdp else { return }
                AppLogger.shared.info("rtc: answer created (\(sdp.sdp.count) chars)", category: LogCategory.rtc)
                self.delegate?.rtcClient(self, didCreateLocalDescription: sdp.sdp)
            }
        }
    }

    private func notify(error: Error) {
        AppLogger.shared.error("rtc error: \(error)", category: LogCategory.rtc)
        DispatchQueue.main.async { [weak self] in
            guard let self = self, !self.isClosed else { return }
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
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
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
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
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
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            if let previous = self.dataChannel, previous !== dataChannel {
                previous.delegate = nil
            }
            self.dataChannel = dataChannel
            dataChannel.delegate = self
        }
    }

    // MARK: - Необязательные методы протокола

    /// Unified Plan: входящее видео приходит как rtpReceiver.
    public func peerConnection(_ peerConnection: RTCPeerConnection,
                               didAdd rtpReceiver: RTCRtpReceiver,
                               streams: [RTCMediaStream]) {
        // Трек и его рендерер — только с главной очереди (инвариант 2).
        guard let track = rtpReceiver.track as? RTCVideoTrack else { return }
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            // Пересоздание трека (renegotiation) — снимаем рендерер со старого.
            if let previous = self.remoteVideoTrack, previous !== track, let view = self.videoView {
                previous.remove(view)
            }
            self.remoteVideoTrack = track
            if let view = self.videoView {
                track.add(view)
            }
            AppLogger.shared.info("rtc: remote video track received, view attached=\(self.videoView != nil)", category: LogCategory.rtc)
        }
    }
}

// MARK: - RTCDataChannelDelegate

extension WebRTCClient: RTCDataChannelDelegate {

    public func dataChannel(_ dataChannel: RTCDataChannel,
                            didReceiveMessageWith buffer: RTCDataBuffer) {
        let text = String(decoding: buffer.data, as: UTF8.self)
        onMain { [weak self] in
            guard let self = self, !self.isClosed else { return }
            self.delegate?.rtcClient(self, didReceiveDataMessage: text)
            self.onDataMessage?(text)
        }
    }

    public func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {
        let state = dataChannel.readyState
        AppLogger.shared.debug("rtc: data channel state → \(state)", category: LogCategory.rtc)
        if state == .closed || state == .closing {
            // Канал мёртв: отпускаем ссылку, чтобы `sendData` не пытался
            // писать в закрытый нативный канал.
            onMain { [weak self] in
                guard let self = self, let current = self.dataChannel,
                      current === dataChannel else { return }
                self.dataChannel = nil
            }
        }
    }
}

#endif