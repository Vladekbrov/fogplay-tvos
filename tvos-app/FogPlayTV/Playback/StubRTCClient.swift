import Foundation
import FogPlayCore

/// Заглушка RTC-клиента: используется, когда xcframework GoogleWebRTC не
/// подключён к таргету (так собирается CI и так приложение открывается без
/// реального медиа).
///
/// Сигналинг при этом работает полностью: хендшейк видно в логах, сессия
/// доходит до `.streaming`. Не работает только медиа-путь — видео и звука нет,
/// а data channel не отправляет ввод на сервер. Для настоящего стрима
/// подключите GoogleWebRTC (см. README) — тогда компилируется
/// `WebRTCClient.swift`.
public final class StubRTCClient: RTCClient, DataChannelSink {

    public weak var delegate: RTCClientDelegate?
    public var onDataMessage: ((String) -> Void)?

    public init() {}

    // MARK: - RTCClient

    public func configure(iceServers: [IceServer], iceTransportPolicy: IceTransportPolicy) {
        // PeerConnection нет — только фиксируем конфигурацию в логе.
    }

    public func setRemoteDescription(_ sdp: String) {
        // Сразу «отвечаем» тем же SDP, чтобы стейт-машина прошла полный путь
        // и в логах был виден точный ответ, который ушёл бы на сервер.
        delegate?.rtcClient(self, didCreateLocalDescription: sdp)
    }

    public func addRemoteCandidate(_ candidate: RemoteIceCandidate) {}

    public func setLocalDescription(_ sdp: String) {}

    public func sendData(_ text: String) {}

    public func close() {}
}