import Foundation

/// Генератор `clientHash = sessionId + 5 случайных символов`
/// (`lh/d0.java`, конструктор: `SecureRandom` из алфавита
/// `0123456789qwertyuiopasdfghjklzxcvbnm`).
public protocol ClientHashGenerator {
    func randomSuffix() -> String
}

public struct SystemClientHashGenerator: ClientHashGenerator {
    public static let alphabet = Array("0123456789qwertyuiopasdfghjklzxcvbnm")

    public init() {}

    public func randomSuffix() -> String {
        var result = ""
        for _ in 0..<5 {
            if let character = SystemClientHashGenerator.alphabet.randomElement() {
                result.append(character)
            }
        }
        return result
    }
}

public extension RemotePlaySession {
    /// Параметры сессии.
    struct Options {
        /// `sessionId` — строка из ответа `/api/order/create/` (поле `url`).
        public let sessionId: String
        /// `controlOnly` → `control_only` в `init_webrtc`.
        public var controlOnly: Bool
        /// relay-only (TURN only) → `iceTransportPolicy: "relay"`.
        public var relayOnly: Bool
        /// `gamepad` / `isPS` в `init_webrtc` (шлются только если не nil).
        public var gamepad: Bool?
        public var isPS: Bool?
        /// Предпочтительный видео-кодек: PT переносится в начало `m=video`.
        public var preferredVideoCodec: String
        /// Удалять ISAC из `m=audio` (в `lh/z.java` за флагом `q`, который
        /// в коде никогда не выставляется в true → по умолчанию выключено).
        public var removeISAC: Bool
        /// ID extmap'ов, вырезаемых из answer (`lh/v.java`: `a=extmap:5`).
        public var stripExtmapIDs: [Int]

        public init(
            sessionId: String,
            controlOnly: Bool = false,
            relayOnly: Bool = false,
            gamepad: Bool? = nil,
            isPS: Bool? = nil,
            preferredVideoCodec: String = "H265",
            removeISAC: Bool = false,
            stripExtmapIDs: [Int] = [5]
        ) {
            self.sessionId = sessionId
            self.controlOnly = controlOnly
            self.relayOnly = relayOnly
            self.gamepad = gamepad
            self.isPS = isPS
            self.preferredVideoCodec = preferredVideoCodec
            self.removeISAC = removeISAC
            self.stripExtmapIDs = stripExtmapIDs
        }
    }
}

public protocol RemotePlaySessionDelegate: AnyObject {
    func remotePlaySession(_ session: RemotePlaySession, didChangeState state: RemotePlaySession.State)
    /// Стрим готов: получен offer, ответ отправлен.
    func remotePlaySessionDidStartStreaming(_ session: RemotePlaySession)
    func remotePlaySession(_ session: RemotePlaySession, didFailWithError error: Error)
    /// Информационное сообщение сервера (`connection_info`).
    func remotePlaySession(_ session: RemotePlaySession, didReceiveInfo info: String)
}

/// Стейт-машина игровой сессии — порт связки `sh/u.java` + `lh/d0.java` + `lh/z.java`.
///
/// Последовательность (по коду Android-клиента):
/// ```
/// STOMP connect → CONNECTED → SUBSCRIBE /topic/{clientHash}/client
///   → enabled (на первый серверный кадр; также шлём сразу после подписки)
///   → init (ICE-серверы) → init_webrtc
///   → offer → setRemoteDescription → createAnswer
///   → answer (SDP: prefer H265, strip extmap:5, base64)
///   → ice_candidate (только candidate, без sdpMLineIndex)
///   → data channel: ping↔pong, ввод
/// ```
public final class RemotePlaySession {

    // MARK: Public state

    public enum State: Equatable {
        case idle
        case connecting
        case connected
        case negotiating
        case streaming
        case disconnecting
        case finished
        case failed(String)
    }

    public private(set) var state: State = .idle {
        didSet { delegate?.remotePlaySession(self, didChangeState: state) }
    }
    public let options: Options
    public private(set) var clientHash: String
    public weak var delegate: RemotePlaySessionDelegate?

    /// Топик для подписки (входящие сообщения сервера).
    public var clientTopic: String { "/topic/\(clientHash)/client" }
    /// Топик для отправки (исходящие сообщения клиента).
    public var serverTopic: String { "/topic/\(options.sessionId)/server" }

    // MARK: Private

    private let stomp: StompChannel
    private let rtc: RTCClient
    private let hashGenerator: ClientHashGenerator
    private var iceServers: [IceServer] = []
    private var remoteCandidates: [RemoteIceCandidate] = []
    private var remoteDescriptionSet = false
    private var localDescriptionSent = false
    private var enabledSent = false

    // MARK: - Init

    public init(
        options: Options,
        stomp: StompChannel,
        rtc: RTCClient,
        hashGenerator: ClientHashGenerator = SystemClientHashGenerator(),
        clientHashOverride: String? = nil
    ) {
        self.options = options
        self.stomp = stomp
        self.rtc = rtc
        self.hashGenerator = hashGenerator
        self.clientHash = clientHashOverride ?? (options.sessionId + hashGenerator.randomSuffix())
        self.stomp.delegate = self
        self.rtc.delegate = self
    }

    // MARK: - Lifecycle

    public func start() {
        guard state == .idle else { return }
        state = .connecting
        stomp.connect()
    }

    public func disconnect() {
        guard state != .finished, state != .disconnecting else { return }
        state = .disconnecting
        rtc.close()
        stomp.disconnect()
        state = .finished
    }

    /// Повторная отправка `enabled` (keep-alive; Android постит отложенную
    /// проверку соединения через 5 c после `enabled`).
    public func sendEnabled() {
        sendClientMessage(.enabled(clientHash: clientHash))
        enabledSent = true
    }

    // MARK: - Input

    /// Отправляет сообщение ввода по data channel.
    public func send(_ input: InputMessage) {
        rtc.sendData(input.wireString())
    }

    /// Отправляет состояние геймпада (удобная обёртка).
    public func send(gamepadState: GamepadState, index: Int = 0, isPS: Bool = false) {
        send(.gamepad(GamepadMessage(index: index, isPS: isPS, state: gamepadState)))
    }

    // MARK: - Signaling

    private func sendClientMessage(_ message: ClientSignalingMessage) {
        stomp.send(destination: serverTopic, body: message.wireString(), additionalHeaders: [
            StompHeader(name: "content-type", value: "application/json"),
            StompHeader(name: "client-hash", value: clientHash)
        ])
    }

    private func handleServerMessage(_ message: ServerSignalingMessage) {
        switch message {
        case .init_(let servers):
            iceServers = servers
            rtc.configure(
                iceServers: servers,
                iceTransportPolicy: options.relayOnly ? .relay : .all
            )
            sendClientMessage(.initWebRTC(
                clientHash: clientHash,
                controlOnly: options.controlOnly,
                iceTransportPolicy: options.relayOnly ? .relay : .all,
                gamepad: options.gamepad,
                isPS: options.isPS
            ))
            state = .negotiating

        case .offer(let type, let sdp):
            guard type == "offer" else { return }
            remoteDescriptionSet = true
            rtc.setRemoteDescription(sdp)
            // Кандидаты, пришедшие раньше offer, применяем теперь
            // (Android: `z.a()` после setRemoteDescription).
            for candidate in remoteCandidates {
                rtc.addRemoteCandidate(candidate)
            }
            remoteCandidates.removeAll()

        case .candidate(let sdpMLineIndex, let candidate):
            let remote = RemoteIceCandidate(sdp: candidate, sdpMLineIndex: sdpMLineIndex, sdpMid: "")
            if remoteDescriptionSet {
                rtc.addRemoteCandidate(remote)
            } else {
                remoteCandidates.append(remote)
            }

        case .connectionInfo(let status):
            delegate?.remotePlaySession(self, didReceiveInfo: status)

        case .unknown:
            // Android логирует "Unknown message type: <id>" и продолжает.
            break
        }
    }
}

// MARK: - StompChannelDelegate

extension RemotePlaySession: StompChannelDelegate {
    public func stompChannelDidConnect(_ channel: StompChannel) {
        state = .connected
        // Android создаёт подписки до connect() и получает первый MESSAGE,
        // который и запускает `enabled`. Шлём сразу — и на первый кадр тоже
        // (защита от серверов, молчащих до первого клиентского сообщения).
        channel.subscribe(destination: clientTopic, id: "sub-0")
        if !enabledSent {
            sendEnabled()
        }
    }

    public func stompChannel(_ channel: StompChannel, didReceiveFrame frame: StompFrame) {
        if frame.command == "ERROR" {
            fail("STOMP ERROR: \(frame.body ?? "")")
            return
        }
        guard frame.command == "MESSAGE", let body = frame.body else { return }

        do {
            let message = try ServerSignalingMessage.parse(body)
            if !enabledSent {
                sendEnabled()
            }
            handleServerMessage(message)
        } catch {
            fail("Server message parsing error: \(error)")
        }
    }

    public func stompChannel(_ channel: StompChannel, didDisconnectWithError error: Error?) {
        if state != .finished, state != .disconnecting {
            fail(error.map { "\($0)" } ?? "STOMP disconnected")
        }
    }

    private func fail(_ reason: String) {
        guard state != .failed(reason), state != .finished else { return }
        state = .failed(reason)
        delegate?.remotePlaySession(self, didFailWithError: SessionError.failed(reason))
    }
}

// MARK: - RTCClientDelegate

extension RemotePlaySession: RTCClientDelegate {
    public func rtcClient(_ client: RTCClient, didCreateLocalDescription sdp: String) {
        guard !localDescriptionSent else { return }
        localDescriptionSent = true

        // Мангнг SDP ответа — точный порт lh/v.java (case 2) и lh/z.java:m().
        var munged = sdp
        if options.removeISAC {
            // lh/v.java:91 — m(sdp, "ISAC", true): поднять ISAC в начало m=audio.
            munged = SDPMunging.preferCodec(munged, "ISAC", audio: true)
        }
        if !options.preferredVideoCodec.isEmpty {
            munged = SDPMunging.preferCodec(munged, options.preferredVideoCodec)
        }
        rtc.setLocalDescription(munged)

        // Вырезание a=extmap:5 и base64-обёртка (lh/v.java, case 10).
        var stripped = munged
        for id in options.stripExtmapIDs {
            stripped = SDPMunging.stripExtmap(stripped, id: id)
        }
        sendClientMessage(.answer(sdp: stripped))
        state = .streaming
        delegate?.remotePlaySessionDidStartStreaming(self)
    }

    public func rtcClient(_ client: RTCClient, didGenerateLocalCandidate candidate: RemoteIceCandidate) {
        // Внимание: без sdpMLineIndex — как в Android (lh/v.java, case 11).
        sendClientMessage(.iceCandidate(candidate: candidate.sdp))
    }

    public func rtcClient(_ client: RTCClient, didReceiveDataMessage text: String) {
        guard let message = DataChannelMessage.parse(text) else { return }
        switch message {
        case .ping:
            if let pong = DataChannelMessage.pong(for: message), let json = pong.json() {
                rtc.sendData(json.serialize())
            }
        default:
            break
        }
    }

    public func rtcClient(_ client: RTCClient, didChangeState newState: RTCConnectionState) {
        switch newState {
        case .failed:
            fail("Peer connection failed")
        case .closed:
            if state != .finished { fail("Peer connection closed") }
        default:
            break
        }
    }

    public func rtcClient(_ client: RTCClient, didFailWithError error: Error) {
        fail("RTC error: \(error)")
    }
}

public enum SessionError: Error, Equatable {
    case failed(String)
}