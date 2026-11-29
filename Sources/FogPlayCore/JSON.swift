import Foundation

/// Упорядоченное JSON-значение + детерминированный сериализатор и парсер.
///
/// Используется собственное представление (а не `Codable`/`JSONSerialization`),
/// потому что:
///   * порядок ключей в wire-сообщениях важен для байт-точных тестов;
///   * поведение `JSONSerialization` с числами различается между платформами
///     (Darwin vs swift-corelibs-foundation), а порт должен собираться и на Windows.
public enum JSON {
    case object([(String, JSON)])
    case array([JSON])
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case null
}

// MARK: - Serialization

extension JSON {
    /// Сериализует в компактную JSON-строку (без пробелов).
    public func serialize() -> String {
        var out = ""
        write(to: &out)
        return out
    }

    public func data() -> Data {
        Data(serialize().utf8)
    }

    private func write(to out: inout String) {
        switch self {
        case .null:
            out += "null"
        case .bool(let b):
            out += b ? "true" : "false"
        case .int(let i):
            out += String(i)
        case .double(let d):
            out += JSON.formatDouble(d)
        case .string(let s):
            out += "\""
            JSON.escape(s, into: &out)
            out += "\""
        case .array(let items):
            out += "["
            for (index, item) in items.enumerated() {
                if index > 0 { out += "," }
                item.write(to: &out)
            }
            out += "]"
        case .object(let pairs):
            out += "{"
            for (index, pair) in pairs.enumerated() {
                if index > 0 { out += "," }
                out += "\""
                JSON.escape(pair.0, into: &out)
                out += "\":"
                pair.1.write(to: &out)
            }
            out += "}"
        }
    }

    private static func formatDouble(_ d: Double) -> String {
        if d.isNaN || d.isInfinite { return "0" }
        // Целые значения пишем как "0.0" — точный wire-формат Android-клиента
        // (Java JSONObject сериализует Double через String.valueOf → "0.0").
        if d == d.rounded() && abs(d) < 1e15 {
            return String(Int64(d)) + ".0"
        }
        return String(d)
    }

    private static func escape(_ s: String, into out: inout String) {
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if scalar.value < 0x20 {
                    out += String(format: "\\u%04x", scalar.value)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
    }
}

// MARK: - Convenience accessors

extension JSON {
    public var stringValue: String? {
        switch self {
        case .string(let s): return s
        // Числа строками приходят в обе стороны: service_fee: 0 (int),
        // price: "42" (string) — приводим к строке, а не теряем поле.
        case .int(let i): return String(i)
        case .double(let d): return JSON.formatDouble(d)
        case .bool(let b): return b ? "true" : "false"
        default: return nil
        }
    }

    public var intValue: Int? {
        switch self {
        case .int(let i): return i
        case .double(let d) where d == d.rounded(): return Int(d)
        // Числа строками тоже приходят — см. doubleValue.
        case .string(let s): return Int(s.replacingOccurrences(of: ",", with: "."))
        default: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .double(let d): return d
        case .int(let i): return Double(i)
        // Живой сервер присылает числа строками: price_with_discount: "35",
        // paymentAmount: "35,00" — без этого парсинг терял цену.
        case .string(let s): return Double(s.replacingOccurrences(of: ",", with: "."))
        default: return nil
        }
    }

    public var boolValue: Bool? {
        if case .bool(let b) = self { return b }
        return nil
    }

    public var objectValue: [(String, JSON)]? {
        if case .object(let pairs) = self { return pairs }
        return nil
    }

    public var arrayValue: [JSON]? {
        if case .array(let items) = self { return items }
        return nil
    }

    /// Значение по ключу (без учёта порядка).
    public subscript(key: String) -> JSON? {
        if case .object(let pairs) = self {
            for pair in pairs where pair.0 == key { return pair.1 }
        }
        return nil
    }
}

// MARK: - Parser

public enum JSONParseError: Error, Equatable {
    case unexpectedEnd
    case unexpectedCharacter(Character, offset: Int)
    case invalidNumber(offset: Int)
}

/// Минимальный рекурсивный JSON-парсер. Порядок ключей объектов сохраняется.
public enum JSONParser {
    public static func parse(_ text: String) throws -> JSON {
        let chars = Array(text)
        var index = 0
        skipWhitespace(chars, &index)
        let value = try parseValue(chars, &index)
        skipWhitespace(chars, &index)
        if index != chars.count {
            throw JSONParseError.unexpectedCharacter(chars[index], offset: index)
        }
        return value
    }

    public static func parse(_ data: Data) throws -> JSON {
        guard let text = String(data: data, encoding: .utf8) else {
            throw JSONParseError.unexpectedEnd
        }
        return try parse(text)
    }

    private static func skipWhitespace(_ chars: [Character], _ index: inout Int) {
        while index < chars.count {
            let c = chars[index]
            if c == " " || c == "\t" || c == "\n" || c == "\r" {
                index += 1
            } else {
                return
            }
        }
    }

    private static func parseValue(_ chars: [Character], _ index: inout Int) throws -> JSON {
        guard index < chars.count else { throw JSONParseError.unexpectedEnd }
        switch chars[index] {
        case "{": return try parseObject(chars, &index)
        case "[": return try parseArray(chars, &index)
        case "\"": return .string(try parseString(chars, &index))
        case "t", "f": return try parseBool(chars, &index)
        case "n": return try parseNull(chars, &index)
        default: return try parseNumber(chars, &index)
        }
    }

    private static func parseObject(_ chars: [Character], _ index: inout Int) throws -> JSON {
        index += 1 // '{'
        var pairs: [(String, JSON)] = []
        skipWhitespace(chars, &index)
        if index < chars.count, chars[index] == "}" {
            index += 1
            return .object(pairs)
        }
        while true {
            skipWhitespace(chars, &index)
            guard index < chars.count, chars[index] == "\"" else {
                throw JSONParseError.unexpectedCharacter(index < chars.count ? chars[index] : " ", offset: index)
            }
            let key = try parseString(chars, &index)
            skipWhitespace(chars, &index)
            guard index < chars.count, chars[index] == ":" else {
                throw JSONParseError.unexpectedCharacter(index < chars.count ? chars[index] : " ", offset: index)
            }
            index += 1
            skipWhitespace(chars, &index)
            let value = try parseValue(chars, &index)
            pairs.append((key, value))
            skipWhitespace(chars, &index)
            guard index < chars.count else { throw JSONParseError.unexpectedEnd }
            if chars[index] == "," {
                index += 1
                continue
            } else if chars[index] == "}" {
                index += 1
                return .object(pairs)
            } else {
                throw JSONParseError.unexpectedCharacter(chars[index], offset: index)
            }
        }
    }

    private static func parseArray(_ chars: [Character], _ index: inout Int) throws -> JSON {
        index += 1 // '['
        var items: [JSON] = []
        skipWhitespace(chars, &index)
        if index < chars.count, chars[index] == "]" {
            index += 1
            return .array(items)
        }
        while true {
            skipWhitespace(chars, &index)
            let value = try parseValue(chars, &index)
            items.append(value)
            skipWhitespace(chars, &index)
            guard index < chars.count else { throw JSONParseError.unexpectedEnd }
            if chars[index] == "," {
                index += 1
                continue
            } else if chars[index] == "]" {
                index += 1
                return .array(items)
            } else {
                throw JSONParseError.unexpectedCharacter(chars[index], offset: index)
            }
        }
    }

    private static func parseString(_ chars: [Character], _ index: inout Int) throws -> String {
        index += 1 // '"'
        var out = ""
        while index < chars.count {
            let c = chars[index]
            if c == "\"" {
                index += 1
                return out
            }
            if c == "\\" {
                index += 1
                guard index < chars.count else { throw JSONParseError.unexpectedEnd }
                let esc = chars[index]
                switch esc {
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                case "/": out.append("/")
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                case "b": out.append("\u{08}")
                case "f": out.append("\u{0C}")
                case "u":
                    guard index + 4 < chars.count else { throw JSONParseError.unexpectedEnd }
                    let hex = String(chars[(index + 1)...(index + 4)])
                    guard let code = UInt32(hex, radix: 16) else {
                        throw JSONParseError.invalidNumber(offset: index)
                    }
                    out.append(Character(UnicodeScalar(code)!))
                    index += 4
                default:
                    throw JSONParseError.unexpectedCharacter(esc, offset: index)
                }
                index += 1
            } else {
                out.append(c)
                index += 1
            }
        }
        throw JSONParseError.unexpectedEnd
    }

    private static func parseBool(_ chars: [Character], _ index: inout Int) throws -> JSON {
        if chars[index] == "t" {
            guard index + 3 < chars.count,
                  chars[index + 1] == "r", chars[index + 2] == "u", chars[index + 3] == "e"
            else { throw JSONParseError.unexpectedCharacter(chars[index], offset: index) }
            index += 4
            return .bool(true)
        }
        guard index + 4 < chars.count,
              chars[index + 1] == "a", chars[index + 2] == "l", chars[index + 3] == "s", chars[index + 4] == "e"
        else { throw JSONParseError.unexpectedCharacter(chars[index], offset: index) }
        index += 5
        return .bool(false)
    }

    private static func parseNull(_ chars: [Character], _ index: inout Int) throws -> JSON {
        guard index + 3 < chars.count,
              chars[index + 1] == "u", chars[index + 2] == "l", chars[index + 3] == "l"
        else { throw JSONParseError.unexpectedCharacter(chars[index], offset: index) }
        index += 4
        return .null
    }

    private static func parseNumber(_ chars: [Character], _ index: inout Int) throws -> JSON {
        let start = index
        var isDouble = false
        if index < chars.count, chars[index] == "-" { index += 1 }
        while index < chars.count {
            let c = chars[index]
            if c.isNumber || c == "-" || c == "+" {
                index += 1
            } else if c == "." || c == "e" || c == "E" {
                isDouble = true
                index += 1
            } else {
                break
            }
        }
        guard index > start else { throw JSONParseError.invalidNumber(offset: start) }
        let token = String(chars[start..<index])
        if !isDouble, let int = Int(token) {
            return .int(int)
        }
        guard let double = Double(token) else {
            throw JSONParseError.invalidNumber(offset: start)
        }
        return .double(double)
    }
}