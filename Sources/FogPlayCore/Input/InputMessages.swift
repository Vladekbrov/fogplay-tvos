import Foundation

/// Модификаторы клавиатурных событий (в Android-клиенте всегда `false`).
public struct KeyModifiers: OptionSet, Equatable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let ctrl = KeyModifiers(rawValue: 1 << 0)
    public static let shift = KeyModifiers(rawValue: 1 << 1)
    public static let alt = KeyModifiers(rawValue: 1 << 2)
}

/// Тип события клавиатуры.
public enum KeyEventKind: String {
    case keydown
    case keyup
}

/// Тип события кнопки мыши.
public enum MouseButtonKind: String {
    case mousedown
    case mouseup
}

/// Кнопка мыши: 0 — левая, 1 — средняя, 2 — правая (`cg/d.java`).
public enum MouseButton: Int {
    case left = 0
    case middle = 1
    case right = 2
}

/// Сообщения ввода, отправляемые по WebRTC DataChannel (`cg/d.java`).
///
/// Обёртка `{"id":<event>,"data":{...}}` используется для клавиатуры, мыши и
/// текста; `gamepad` и `keyboard_locale_info_request` отправляются без обёртки.
public enum InputMessage {
    case key(KeyEventKind, code: String, modifiers: KeyModifiers)
    case mouseButton(MouseButtonKind, button: MouseButton)
    case mouseMove(frameWidth: Int, frameHeight: Int, x: Int, y: Int, screenWidth: Int, screenHeight: Int)
    case mouseWheel(dy: Int)
    case unicodeInput(String)
    case keyboardLocaleInfoRequest
    case gamepad(GamepadMessage)
    /// Пинг для измерения задержки: `{"id":"ping","ts":N}`.
    case ping(timestamp: Int64)

    // MARK: - JSON

    public func json() -> JSON {
        switch self {
        case .key(let kind, let code, let modifiers):
            return wrapped(kind.rawValue, data: .object([
                ("code", .string(code)),
                ("ctrlKey", .bool(modifiers.contains(.ctrl))),
                ("shiftKey", .bool(modifiers.contains(.shift))),
                ("altKey", .bool(modifiers.contains(.alt)))
            ]))

        case .mouseButton(let kind, let button):
            return wrapped(kind.rawValue, data: .object([
                ("button", .int(button.rawValue))
            ]))

        case .mouseMove(let frameWidth, let frameHeight, let x, let y, let screenWidth, let screenHeight):
            // Порядок полей как в cg.d.G: width, height, frameWidth, frameHeight, x, y, controls_type
            return wrapped("mousemove", data: .object([
                ("width", .int(screenWidth)),
                ("height", .int(screenHeight)),
                ("frameWidth", .int(frameWidth)),
                ("frameHeight", .int(frameHeight)),
                ("x", .int(x)),
                ("y", .int(y)),
                ("controls_type", .string("default"))
            ]))

        case .mouseWheel(let dy):
            return wrapped("mousewheel", data: .object([("dy", .int(dy))]))

        case .unicodeInput(let text):
            return wrapped("unicode_input", data: .object([
                ("input", .string(base64UTF16LE(text)))
            ]))

        case .keyboardLocaleInfoRequest:
            return .object([("id", .string("keyboard_locale_info_request"))])

        case .gamepad(let message):
            return message.json()
        case .ping(let timestamp):
            return .object([("id", .string("ping")), ("ts", .int(Int(timestamp)))])
        }
    }

    public func wireString() -> String {
        json().serialize()
    }

    private func wrapped(_ id: String, data: JSON) -> JSON {
        .object([("id", .string(id)), ("data", data)])
    }

    /// base64(UTF-16LE) — как в `ru.mts.remoteplay.input.d0.commitText`.
    private func base64UTF16LE(_ text: String) -> String {
        let utf16 = Array(text.utf16)
        var bytes = [UInt8]()
        bytes.reserveCapacity(utf16.count * 2)
        for unit in utf16 {
            bytes.append(UInt8(unit & 0xFF))
            bytes.append(UInt8((unit >> 8) & 0xFF))
        }
        return Data(bytes).base64EncodedString()
    }
}

/// Разбор входящих сообщений data channel: `ping` → `pong`, `stats`, `clients`,
/// `gamepad_notification`, `keyboard_locale_response`.
public enum DataChannelMessage {
    case ping(timestamp: Int64)
    case pong(timestamp: Int64)
    case stats(fps: Int, preset: String, resolutions: [(Int, Int)], encodeFull: Double?, gpuUsage: Double?)
    case gamepadNotification(index: Int, largeMotor: Double, smallMotor: Double)
    case keyboardLocale(currentLocale: String)
    case unknown(id: String)

    /// Ответ на `ping` — `{"id":"pong","ts":N}` (`lh/c.java`).
    public static func pong(for ping: DataChannelMessage) -> DataChannelMessage? {
        if case .ping(let timestamp) = ping { return .pong(timestamp: timestamp) }
        return nil
    }

    public func json() -> JSON? {
        switch self {
        case .ping(let ts): return .object([("id", .string("ping")), ("ts", .int(Int(ts)))])
        case .pong(let ts): return .object([("id", .string("pong")), ("ts", .int(Int(ts)))])
        case .keyboardLocale(let locale):
            return .object([("id", .string("keyboard_locale_response")), ("currentLocale", .string(locale))])
        default: return nil
        }
    }

    public static func parse(_ text: String) -> DataChannelMessage? {
        guard let root = try? JSONParser.parse(text),
              let id = root["id"]?.stringValue else { return nil }

        switch id {
        case "ping":
            guard let ts = root["ts"]?.intValue else { return nil }
            return .ping(timestamp: Int64(ts))
        case "pong":
            guard let ts = root["ts"]?.intValue else { return nil }
            return .pong(timestamp: Int64(ts))
        case "stats":
            let fps = root["fps"]?.intValue ?? 0
            let preset = root["preset"]?.stringValue ?? ""
            var resolutions: [(Int, Int)] = []
            if let raw = root["resolutions"]?.arrayValue {
                for item in raw {
                    if case .array(let pair) = item, pair.count == 2,
                       let width = pair[0].intValue, let height = pair[1].intValue {
                        resolutions.append((width, height))
                    }
                }
            }
            return .stats(fps: fps, preset: preset, resolutions: resolutions,
                          encodeFull: root["encodefull"]?.doubleValue,
                          gpuUsage: root["gpu_usage"]?.doubleValue)
        case "gamepad_notification":
            let index = root["index"]?.intValue ?? 0
            return .gamepadNotification(index: index,
                                        largeMotor: root["large_motor"]?.doubleValue ?? 0,
                                        smallMotor: root["small_motor"]?.doubleValue ?? 0)
        case "keyboard_locale_response":
            return .keyboardLocale(currentLocale: root["currentLocale"]?.stringValue ?? "")
        default:
            return .unknown(id: id)
        }
    }
}