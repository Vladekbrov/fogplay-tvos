import Foundation

/// Уровень записи журнала.
public enum LogLevel: String, Comparable, CaseIterable {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"

    var rank: Int {
        switch self {
        case .debug: return 0
        case .info: return 1
        case .warning: return 2
        case .error: return 3
        }
    }

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rank < rhs.rank
    }
}

/// Категории журнала — по подсистемам приложения.
public enum LogCategory {
    public static let app = "app"
    public static let http = "http"
    public static let auth = "auth"
    public static let session = "session"
    public static let signaling = "signaling"
    public static let rtc = "rtc"
    public static let ui = "ui"
}

/// Одна запись журнала.
///
/// Время форматируется в строку в момент записи (под замком `AppLogger`):
/// `DateFormatter` не потокобезопасен, а журнал читается из HTTP-сервера
/// параллельно с записью.
public struct LogEntry: Equatable, Identifiable {
    /// Порядковый номер записи (монотонно растёт).
    public let id: Int
    /// Время в виде `HH:mm:ss.SSS` — форматируется под замком логгера.
    public let time: String
    public let level: LogLevel
    public let category: String
    public let message: String

    public init(id: Int, time: String, level: LogLevel, category: String, message: String) {
        self.id = id
        self.time = time
        self.level = level
        self.category = category
        self.message = message
    }

    /// Строковое представление для текстовой выгрузки.
    public var line: String {
        "\(time) \(level.rawValue) \(category) — \(message)"
    }
}

/// Журнал приложения: кольцевой буфер в памяти + текстовая/JSON-выгрузка.
///
/// Зачем: когда сессия умирает молча (деньги списаны, а стрима нет),
/// причина нужно увидеть без Xcode и без кабеля. Весь стек пишет сюда —
/// HTTP (`APIClient`), сигналинг (`RemotePlaySession`, `StompWebSocketClient`),
/// WebRTC (`WebRTCClient`), UI (`SessionController`) — а `LogHTTPServer`
/// отдаёт журнал в браузер по адресу Apple TV в локальной сети.
///
/// Журнал остаётся на устройстве: наружу ничего не уходит, доступ по HTTP
/// защищён случайным суффиксом пути (см. `LogHTTPServer`).
public final class AppLogger {

    public static let shared = AppLogger()

    private let lock = NSLock()
    private var buffer: [LogEntry] = []
    private var sequence = 0

    /// Максимальное число хранимых записей; старые вытесняются.
    public let capacity: Int
    /// Сообщения длиннее обрезаются — SDP и JSON бывают по сотням килобайт.
    public let maxMessageLength: Int

    public init(capacity: Int = 3000, maxMessageLength: Int = 4000) {
        self.capacity = max(1, capacity)
        self.maxMessageLength = max(64, maxMessageLength)
    }

    // MARK: - Запись

    public func log(_ message: String, level: LogLevel = .info, category: String = LogCategory.app) {
        let truncated: String
        if message.count > maxMessageLength {
            truncated = String(message.prefix(maxMessageLength))
                + "… [обрезано, всего \(message.count) символов]"
        } else {
            truncated = message
        }

        lock.lock()
        sequence += 1
        let entry = LogEntry(
            id: sequence,
            time: Self.timeFormatter.string(from: Date()),
            level: level,
            category: category,
            message: truncated
        )
        buffer.append(entry)
        if buffer.count > capacity {
            buffer.removeFirst(buffer.count - capacity)
        }
        lock.unlock()

        #if DEBUG
        print(entry.line)
        #endif
    }

    public func debug(_ message: String, category: String = LogCategory.app) {
        log(message, level: .debug, category: category)
    }

    public func info(_ message: String, category: String = LogCategory.app) {
        log(message, level: .info, category: category)
    }

    public func warning(_ message: String, category: String = LogCategory.app) {
        log(message, level: .warning, category: category)
    }

    public func error(_ message: String, category: String = LogCategory.app) {
        log(message, level: .error, category: category)
    }

    /// Готовый колбэк `(String) -> Void` — для проброса в существующие
    /// лог-замыкания (например, `StompWebSocketClient`).
    public var messageClosure: (String) -> Void {
        { [weak self] message in
            self?.log(message, level: .debug, category: LogCategory.signaling)
        }
    }

    // MARK: - Чтение

    /// Снимок журнала от старой к новой.
    public func entries() -> [LogEntry] {
        lock.lock()
        defer { lock.unlock() }
        return buffer
    }

    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return buffer.count
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        buffer.removeAll()
        AppLogger.shared.log("журнал очищен", level: .info)
    }

    // MARK: - Выгрузка

    /// Текстовая выгрузка: одна строка на запись, от старой к новой.
    public func exportText() -> String {
        entries().map(\.line).joined(separator: "\n")
    }

    /// JSON-массив записей (экранирование вручную — без JSONSerialization,
    /// чтобы формат был предсказуем на всех платформах).
    public func exportJSON() -> String {
        let items = entries().map { entry -> String in
            let escaped = entry.message
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
                .replacingOccurrences(of: "\n", with: "\\n")
                .replacingOccurrences(of: "\r", with: "\\r")
                .replacingOccurrences(of: "\t", with: "\\t")
            return "{\"id\":\(entry.id),\"time\":\"\(entry.time)\","
                + "\"level\":\"\(entry.level.rawValue)\","
                + "\"category\":\"\(entry.category)\","
                + "\"message\":\"\(escaped)\"}"
        }
        return "[\(items.joined(separator: ","))]"
    }

    // MARK: - Формат времени

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()
}