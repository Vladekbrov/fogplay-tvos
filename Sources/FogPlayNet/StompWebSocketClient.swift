import Foundation
import FogPlayCore

#if canImport(Darwin)

/// STOMP-сигналинг поверх `URLSessionWebSocketTask`.
///
/// Точный порт связки Android-клиента `ai/g.java` + `ai/d.java` + `bi/c.java`:
/// * CONNECT содержит ровно два заголовка — `accept-version:1.1,1.2` и
///   `heart-beat:30000,30000` (`lh/d0.java:110-111`);
/// * кадры сериализуются `StompCodec.encode` (без экранирования значений
///   заголовков и без `content-length`);
/// * WebSocket URL — `wss://remoteplay.mts.ru/ws/` (`di/c.java:37`),
///   авторизации на уровне хендшейка нет — «авторизация» сессии идёт через
///   `sessionId` из `/api/order/create/` в именах топиков.
///
/// Кадры, отправленные до CONNECTED, буферизуются и уходят сразу после
/// CONNECTED (Android создаёт подписки до завершения connect()).
public final class StompWebSocketClient: NSObject, StompChannel {

    public weak var delegate: StompChannelDelegate?

    private let url: URL
    private let session: URLSession
    private let parser = StompFrameParser()
    private let queue = DispatchQueue(label: "ru.mts.fogplay.stomp")
    private let log: (String) -> Void

    private var task: URLSessionWebSocketTask?
    private var heartbeatTimer: DispatchSourceTimer?
    private var watchdogTimer: DispatchSourceTimer?
    private var pendingFrames: [StompFrame] = []
    private var lastIncomingActivity = Date()
    private var connected = false
    private var disconnecting = false

    /// Интервал отправки клиентских heartbeat'ов.
    /// Сервер объявляет `heart-beat:30000,30000`, т.е. ждёт кадры не реже
    /// 30 c — отправляем каждые 25 c с запасом.
    public var heartbeatInterval: TimeInterval = 25
    /// Таймаут молчания сервера: если 90 c ни кадров, ни heartbeat'ов — рвём соединение.
    public var serverSilenceTimeout: TimeInterval = 90

    public init(
        url: URL = APIEndpoint.signalingWebSocketURL,
        session: URLSession = .shared,
        log: @escaping (String) -> Void = { _ in }
    ) {
        self.url = url
        self.session = session
        self.log = log
        super.init()
    }

    // MARK: - StompChannel

    public func connect() {
        queue.async { [self] in
            guard self.task == nil else { return }
            self.disconnecting = false
            self.connected = false
            self.parser.reset()
            self.pendingFrames.removeAll()
            self.lastIncomingActivity = Date()

            let webSocketTask = self.session.webSocketTask(with: self.url)
            webSocketTask.maximumMessageSize = 4 * 1024 * 1024
            self.task = webSocketTask
            webSocketTask.resume()
            self.log("STOMP connect \(self.url.absoluteString)")

            self.receiveLoop()
            self.sendFrame(StompFrame(command: "CONNECT", headers: [
                StompHeader(name: "accept-version", value: "1.1,1.2"),
                StompHeader(name: "heart-beat", value: "30000,30000")
            ], body: nil))
        }
    }

    public func disconnect() {
        queue.async { [self] in
            guard self.task != nil else { return }
            self.disconnecting = true
            self.stopTimers()

            // Best-effort DISCONNECT (Android: `ai/g.java:d()`), затем закрытие сокета.
            if self.connected {
                self.sendFrame(StompFrame(command: "DISCONNECT", headers: [], body: nil))
            }
            self.task?.cancel(with: .goingAway, reason: nil)
            self.task = nil
            self.connected = false
            self.parser.reset()
            self.log("STOMP disconnect")

            DispatchQueue.main.async { [self] in
                self.delegate?.stompChannel(self, didDisconnectWithError: nil)
            }
        }
    }

    public func subscribe(destination: String, id: String) {
        enqueue(StompFrame(command: "SUBSCRIBE", headers: [
            StompHeader(name: "destination", value: destination),
            StompHeader(name: "id", value: id)
        ], body: nil))
    }

    public func send(destination: String, body: String, additionalHeaders: [StompHeader]) {
        var headers = [StompHeader(name: "destination", value: destination)]
        var hasContentType = false
        for header in additionalHeaders {
            headers.append(header)
            if header.name.lowercased() == "content-type" { hasContentType = true }
        }
        if !hasContentType {
            headers.append(StompHeader(name: "content-type", value: "application/json"))
        }
        enqueue(StompFrame(command: "SEND", headers: headers, body: body))
    }

    // MARK: - Private: очередь кадров

    private func enqueue(_ frame: StompFrame) {
        queue.async { [self] in
            if self.connected {
                self.sendFrame(frame)
            } else {
                // До CONNECTED копим (Android подписывается заранее).
                self.pendingFrames.append(frame)
                if self.pendingFrames.count > 64 { self.pendingFrames.removeFirst() }
            }
        }
    }

    /// Только с `queue`.
    private func sendFrame(_ frame: StompFrame) {
        guard let task = task else { return }
        task.send(.string(StompCodec.encode(frame))) { [weak self] error in
            if let error = error {
                self?.log("STOMP send failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Private: приём

    private func receiveLoop() {
        task?.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let message):
                self.queue.async {
                    self.handleIncoming(message)
                }
                self.receiveLoop()
            case .failure(let error):
                self.queue.async {
                    self.handleDisconnect(error)
                }
            }
        }
    }

    private func handleIncoming(_ message: URLSessionWebSocketTask.Message) {
        lastIncomingActivity = Date()
        let text: String
        switch message {
        case .string(let value): text = value
        case .data(let data): text = String(decoding: data, as: UTF8.self)
        @unknown default: return
        }
        guard !text.isEmpty else { return }

        for event in parser.append(text) {
            switch event {
            case .heartbeat:
                log("STOMP heartbeat")
            case .frame(let frame):
                handleFrame(frame)
            }
        }
    }

    private func handleFrame(_ frame: StompFrame) {
        log("STOMP frame \(frame.command)")

        switch frame.command {
        case "CONNECTED":
            if !connected {
                connected = true
                startTimers()
                let buffered = pendingFrames
                pendingFrames.removeAll()
                for frame in buffered { sendFrame(frame) }
                DispatchQueue.main.async { [self] in
                    self.delegate?.stompChannelDidConnect(self)
                }
            }

        case "ERROR":
            DispatchQueue.main.async { [self] in
                self.delegate?.stompChannel(self, didReceiveFrame: frame)
            }
            // Сервер прислал ERROR — по STOMP 1.2 соединение закрывается.
            handleDisconnect(StompWebSocketError.serverError(frame.body ?? ""))

        default:
            DispatchQueue.main.async { [self] in
                self.delegate?.stompChannel(self, didReceiveFrame: frame)
            }
        }
    }

    private func handleDisconnect(_ error: Error?) {
        guard !disconnecting else { return }
        disconnecting = true
        stopTimers()
        connected = false
        parser.reset()
        pendingFrames.removeAll()
        task?.cancel(with: .abnormalClosure, reason: nil)
        task = nil
        log("STOMP closed: \(error.map { String(describing: $0) } ?? "clean")")

        DispatchQueue.main.async { [self] in
            self.delegate?.stompChannel(self, didDisconnectWithError: error)
        }
    }

    // MARK: - Private: heartbeat'ы

    private func startTimers() {
        stopTimers()

        let heartbeat = DispatchSource.makeTimerSource(queue: queue)
        heartbeat.schedule(deadline: .now() + heartbeatInterval, repeating: heartbeatInterval, leeway: .seconds(1))
        heartbeat.setEventHandler { [weak self] in
            guard let self = self, self.connected, let task = self.task else { return }
            task.send(.string(StompCodec.heartbeat)) { error in
                if let error = error { self.log("STOMP heartbeat failed: \(error.localizedDescription)") }
            }
        }
        heartbeat.resume()
        heartbeatTimer = heartbeat

        let watchdog = DispatchSource.makeTimerSource(queue: queue)
        watchdog.schedule(deadline: .now() + serverSilenceTimeout, repeating: 15, leeway: .seconds(1))
        watchdog.setEventHandler { [weak self] in
            guard let self = self, self.connected else { return }
            if Date().timeIntervalSince(self.lastIncomingActivity) > self.serverSilenceTimeout {
                self.handleDisconnect(StompWebSocketError.serverSilent)
            }
        }
        watchdog.resume()
        watchdogTimer = watchdog
    }

    private func stopTimers() {
        heartbeatTimer?.cancel()
        heartbeatTimer = nil
        watchdogTimer?.cancel()
        watchdogTimer = nil
    }

    deinit {
        heartbeatTimer?.cancel()
        watchdogTimer?.cancel()
        task?.cancel(with: .goingAway, reason: nil)
    }
}

public enum StompWebSocketError: Error, Equatable, CustomStringConvertible {
    /// Сервер прислал STOMP-кадр ERROR.
    case serverError(String)
    /// Сервер не присылал кадров/heartbeat'ов дольше таймаута.
    case serverSilent

    public var description: String {
        switch self {
        case .serverError(let message): return "STOMP ERROR: \(message)"
        case .serverSilent: return "STOMP server silent"
        }
    }
}

#endif