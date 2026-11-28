#if canImport(WebRTC)
import Foundation
import WebRTC

/// Аудио-устройство-заглушка для WebRTC.
///
/// Зачем: платформенный ADM (audio device module) WebRTC создаёт
/// `AVAudioEngine` с входом — на tvOS это доступ к микрофону, а без
/// `NSMicrophoneUsageDescription` система (TCC) **убивает приложение**
/// ровно в момент старта стрима (проверено по .ips: termination
/// namespace TCC, __TCC_CRASHING_DUE_TO_PRIVACY_VIOLATION__).
/// Настройки `useManualAudio`/`isAudioEnabled` на `RTCAudioSession` не
/// помогают: ADM всё равно инициализирует запись.
///
/// `RTCAudioDevice` — документированная точка расширения: "Implementation
/// is fully responsible for configuring application's AVAudioSession".
/// С этой заглушкой WebRTC не создаёт платформенный ADM, не трогает
/// `AVAudioSession` и микрофон вообще.
///
/// Цена: звука игры нет (звук шёл бы именно через этот модуль). Видео,
/// сигналинг, data channel и ввод не зависят от аудио.
final class NoAudioDevice: NSObject, RTCAudioDevice {

    // Протокол: все методы вызываются с одного потока между
    // initializeWithDelegate и terminate. Заглушка не имеет состояния,
    // кроме флага инициализации, и ничего не делает.

    private var initialized = false

    // Константные параметры: ADM спрашивает их для согласования формата.
    private let sampleRate: Double = 48_000
    private let bufferDuration: TimeInterval = 0.01
    private let channels: NSInteger = 2

    var deviceInputSampleRate: Double { sampleRate }
    var inputIOBufferDuration: TimeInterval { bufferDuration }
    var inputNumberOfChannels: NSInteger { channels }
    var inputLatency: TimeInterval { 0 }
    var deviceOutputSampleRate: Double { sampleRate }
    var outputIOBufferDuration: TimeInterval { bufferDuration }
    var outputNumberOfChannels: NSInteger { channels }
    var outputLatency: TimeInterval { 0 }

    var isInitialized: Bool { initialized }

    // "YES ... или не требуется" — ничего подготавливать не нужно.
    var isPlayoutInitialized: Bool { true }
    var isPlaying: Bool { false }
    var isRecordingInitialized: Bool { true }
    var isRecording: Bool { false }

    func initialize(withDelegate delegate: any RTCAudioDeviceDelegate) -> Bool {
        initialized = true
        return true
    }

    func terminateDevice() -> Bool {
        initialized = false
        return true
    }

    func initializePlayout() -> Bool { true }
    func startPlayout() -> Bool { true }
    func stopPlayout() -> Bool { true }
    func initializeRecording() -> Bool { true }
    func startRecording() -> Bool { true }
    func stopRecording() -> Bool { true }
}
#endif