import Foundation

/// Один заголовок STOMP-кадра.
public struct StompHeader: Equatable, CustomStringConvertible {
    public let name: String
    public let value: String

    public init(name: String, value: String) {
        self.name = name
        self.value = value
    }

    public var description: String { "\(name): \(value)" }
}

/// STOMP-кадр (COMMAND + headers + body), см. спецификацию STOMP 1.2.
///
/// Сериализация побайтово повторяет Android-клиент (`bi/c.java:a()`):
/// ```
/// COMMAND\n
/// name:value\n
/// ...
/// \n
/// BODY\0
/// ```
/// Важно: клиент MTS **не** экранирует значения заголовков и **не** добавляет
/// `content-length` — порт делает то же самое, иначе сервер может получить
/// другие байты, чем ждёт.
public struct StompFrame: Equatable, CustomStringConvertible {
    public let command: String
    public let headers: [StompHeader]
    /// Тело кадра; `nil` — кадр без тела (CONNECT, DISCONNECT, ACK...).
    public let body: String?

    public init(command: String, headers: [StompHeader] = [], body: String? = nil) {
        self.command = command
        self.headers = headers
        self.body = body
    }

    /// Значение заголовка (регистронезависимо, как требует STOMP 1.2).
    public func header(_ name: String) -> String? {
        let lowered = name.lowercased()
        for header in headers where header.name.lowercased() == lowered {
            return header.value
        }
        return nil
    }

    public var description: String {
        "STOMP \(command) \(headers) body=\(body.map { "\"\($0)\"" } ?? "nil")"
    }
}

/// Кодек STOMP: экранирование, сериализация, инкрементальный разбор потока.
public enum StompCodec {

    // MARK: - Escaping (STOMP 1.2 §Headers)

    /// Экранирование значения заголовка: `\` → `\\`, `:` → `\c`,
    /// перевод строки → `\n`, возврат каретки → `\r`.
    public static func escapeHeaderValue(_ value: String) -> String {
        var out = ""
        out.reserveCapacity(value.count + 8)
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": out += "\\\\"
            case ":": out += "\\c"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// Обратное преобразование. Неизвестная escape-последовательность
    /// передаётся как есть (либеральный разбор, как у серверов).
    public static func unescapeHeaderValue(_ value: String) -> String {
        guard value.contains("\\") else { return value }
        var out = ""
        // Итерируем по скалярам (не по Character): String.Iterator отдаёт
        // Character, а unicodeScalars.append принимает только Unicode.Scalar.
        var iterator = value.unicodeScalars.makeIterator()
        while let scalar = iterator.next() {
            if scalar == "\\", let escaped = iterator.next() {
                switch escaped {
                case "\\": out += "\\"
                case "c": out += ":"
                case "n": out += "\n"
                case "r": out += "\r"
                default:
                    out += "\\"
                    out.unicodeScalars.append(escaped)
                }
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    // MARK: - Serialization

    /// Сериализует кадр в строку, завершающуюся нулевым байтом (`\0`).
    /// Точное соответствие `bi.c.a()` Android-клиента.
    public static func encode(_ frame: StompFrame) -> String {
        var out = ""
        out += frame.command
        out += "\n"
        for header in frame.headers {
            out += header.name
            out += ":"
            out += header.value
            out += "\n"
        }
        out += "\n"
        if let body = frame.body {
            out += body
        }
        out += "\0"
        return out
    }

    /// Heartbeat-кадр: одиночный EOL-байт (STOMP 1.2 §Heartbeating).
    public static let heartbeat = "\n"

    // MARK: - Parsing

    /// Разбирает один полный кадр из строки, оканчивающейся на `\0`.
    /// Возвращает `nil`, если данные неполные (нет терминатора).
    public static func decode(_ text: String) -> StompFrame? {
        guard let terminatorIndex = text.firstIndex(of: "\0") else { return nil }
        let payload = String(text[text.startIndex..<terminatorIndex])

        // Конец заголовков — первая пустая строка.
        var separatorLength = 0
        var headerEnd = payload.startIndex
        if let range = payload.range(of: "\n\n") {
            headerEnd = range.lowerBound
            separatorLength = 2
        } else if let range = payload.range(of: "\r\n\r\n") {
            headerEnd = range.lowerBound
            separatorLength = 4
        }

        let headerBlock: String
        let body: String?
        if headerEnd == payload.startIndex && !payload.isEmpty {
            // Пустая строка не найдена, но payload непустой → считаем, что заголовков нет
            // (либеральный разбор: весь payload — command + body).
            headerBlock = payload
            body = nil
        } else {
            headerBlock = String(payload[payload.startIndex..<headerEnd])
            let bodyStart = payload.index(headerEnd, offsetBy: separatorLength)
            body = bodyStart < payload.endIndex ? String(payload[bodyStart..<payload.endIndex]) : ""
        }

        var lines = headerBlock.components(separatedBy: "\n")
        // Уберём \r, если сервер прислал CRLF.
        lines = lines.map { $0.hasSuffix("\r") ? String($0.dropLast()) : $0 }

        guard let command = lines.first, !command.isEmpty else { return nil }
        var headers: [StompHeader] = []
        var index = 1
        while index < lines.count {
            let line = lines[index]
            index += 1
            if line.isEmpty { continue }
            if line.hasPrefix(" ") || line.hasPrefix("\t") {
                // Строка продолжения заголовка (STOMP 1.2 разрешает) — дописываем к предыдущему.
                if let last = headers.popLast() {
                    headers.append(StompHeader(name: last.name, value: last.value + unescapeHeaderValue(line)))
                }
                continue
            }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = String(line[line.startIndex..<colon])
            let rawValue = String(line[line.index(after: colon)...])
            headers.append(StompHeader(name: name, value: unescapeHeaderValue(rawValue)))
        }

        return StompFrame(command: command, headers: headers, body: body)
    }
}

/// Событие разбора потока байтов от сервера.
public enum StompEvent: Equatable {
    case frame(StompFrame)
    case heartbeat
}

/// Инкрементальный парсер потока STOMP-кадров.
///
/// WebSocket может отдать кадр целиком, частями или несколько кадров в одном
/// сообщении — парсер накапливает буфер и выдаёт готовые кадры по мере поступления.
/// Одиночные `\n`/`\r` в потоке — heartbeat'ы, их нельзя терять и нельзя
/// интерпретировать как начало кадра.
public final class StompFrameParser {
    private var buffer = ""

    public init() {}

    /// Добавляет порцию текста и возвращает разобранные события.
    public func append(_ text: String) -> [StompEvent] {
        buffer += text
        var events: [StompEvent] = []

        while true {
            // Heartbeat: буфер начинается с EOL и это не начало кадра.
            if buffer.first == "\n" || buffer.first == "\r" {
                // Несколько EOL подряд = несколько heartbeat'ов.
                buffer.removeFirst()
                events.append(.heartbeat)
                continue
            }

            guard let terminatorIndex = buffer.firstIndex(of: "\0") else { break }
            let frameText = String(buffer[buffer.startIndex...terminatorIndex])
            buffer.removeFirst(frameText.count)
            if let frame = StompCodec.decode(frameText) {
                events.append(.frame(frame))
            }
        }

        return events
    }

    /// Сбрасывает внутренний буфер (при обрыве соединения).
    public func reset() {
        buffer = ""
    }
}