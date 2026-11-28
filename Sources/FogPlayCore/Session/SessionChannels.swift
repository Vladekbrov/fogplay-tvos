import Foundation

// MARK: - STOMP-канал

/// Байтовый/STOMP-уровень сигналинга. Реализация (WebSocket) живёт в `FogPlayNet`,
/// чтобы ядро можно было тестировать без сети.
public protocol StompChannel: AnyObject {
    var delegate: StompChannelDelegate? { get set }
    /// Устанавливает соединение и отправляет CONNECT.
    func connect()
    /// Закрывает соединение (с DISCONNECT, если возможно).
    func disconnect()
    /// Подписка на топик.
    func subscribe(destination: String, id: String)
    /// Отправка кадра SEND с телом `body` (JSON).
    func send(destination: String, body: String, additionalHeaders: [StompHeader])
}

public protocol StompChannelDelegate: AnyObject {
    /// Получен CONNECTED.
    func stompChannelDidConnect(_ channel: StompChannel)
    /// Получен кадр (MESSAGE, ERROR, RECEIPT...).
    func stompChannel(_ channel: StompChannel, didReceiveFrame frame: StompFrame)
    /// Соединение закрыто или оборвано.
    func stompChannel(_ channel: StompChannel, didDisconnectWithError error: Error?)
}

// MARK: - WebRTC

/// Локальный ICE-кандидат, сгенерированный нашим PeerConnection.
public struct RemoteIceCandidate: Equatable {
    public let sdp: String
    public let sdpMLineIndex: Int
    public let sdpMid: String?

    public init(sdp: String, sdpMLineIndex: Int, sdpMid: String? = nil) {
        self.sdp = sdp
        self.sdpMLineIndex = sdpMLineIndex
        self.sdpMid = sdpMid
    }
}

public enum RTCConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case failed
    case closed
}

/// Шем WebRTC: реализация (GoogleWebRTC / WebRTC.framework) — в app-target,
/// в тестах — фейк. Ядро не зависит от платформенного API.
///
/// Контракт потоков: ядро вызывает все методы с главной очереди (STOMP-транспорт
/// доставляет кадры на main). Реализация обязана держать своё состояние там же:
/// колбэки GoogleWebRTC приходят на signaling-Thread, и любой выход к делегату,
/// видео-виду или общему состоянию без hop'а на main — обращение к UIKit не с
/// главной очереди.
///
/// `close()` — полное освобождение ресурсов: после него объект должен быть
/// безопасен для деаллокации (делегаты обнулены, таймеры остановлены, вид
/// отцеплён), а повторные вызовы — безопасны (idempotent).
public protocol RTCClient: AnyObject {
    var delegate: RTCClientDelegate? { get set }

    /// Создаёт PeerConnection с ICE-серверами сервера и политикой транспорта.
    func configure(iceServers: [IceServer], iceTransportPolicy: IceTransportPolicy)

    /// setRemoteDescription(offer).
    func setRemoteDescription(_ sdp: String)

    /// addIceCandidate (серверные кандидаты приходят до создания answer).
    func addRemoteCandidate(_ candidate: RemoteIceCandidate)

    /// setLocalDescription(answer) — SDP уже промангена ядром.
    func setLocalDescription(_ sdp: String)

    /// Отправка текстового сообщения по data channel (ввод).
    func sendData(_ text: String)

    /// Статистика входящего видео (fps, дропы, разрешение) — для метрик
    /// на экране стрима. Реализация на WebRTC; по умолчанию — нули.
    func fetchVideoStatistics(completion: @escaping (VideoStatistics) -> Void)

    /// Полное освобождение ресурсов.
    func close()
}

/// Метрики входящего видеопотока (для оверлея на экране стрима).
public struct VideoStatistics {
    public var fps: Int = 0
    public var frameDrops: Int = 0
    public var width: Int = 0
    public var height: Int = 0

    public init(fps: Int = 0, frameDrops: Int = 0, width: Int = 0, height: Int = 0) {
        self.fps = fps
        self.frameDrops = frameDrops
        self.width = width
        self.height = height
    }
}

extension RTCClient {
    /// Значение по умолчанию: заглушки и фейки метрик не отдают.
    public func fetchVideoStatistics(completion: @escaping (VideoStatistics) -> Void) {
        completion(VideoStatistics())
    }
}

/// Все методы делегата вызываются с главной очереди.
public protocol RTCClientDelegate: AnyObject {
    /// Локальный answer создан (до setLocalDescription).
    func rtcClient(_ client: RTCClient, didCreateLocalDescription sdp: String)
    /// Наш ICE-кандидат готов к отправке на сервер.
    func rtcClient(_ client: RTCClient, didGenerateLocalCandidate candidate: RemoteIceCandidate)
    /// Сервер открыл data channel и прислал сообщение.
    func rtcClient(_ client: RTCClient, didReceiveDataMessage text: String)
    func rtcClient(_ client: RTCClient, didChangeState state: RTCConnectionState)
    func rtcClient(_ client: RTCClient, didFailWithError error: Error)
}