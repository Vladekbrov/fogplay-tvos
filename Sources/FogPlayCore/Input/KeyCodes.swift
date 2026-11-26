import Foundation

/// Коды клавиш в формате DOM `KeyboardEvent.code` — именно такие строки
/// уходят в сообщениях `keydown`/`keyup` (`cg/d.java`).
///
/// Android-клиент шлёт `code` как есть (например `"Backspace"`, `"Space"`,
/// `"KeyA"`), поэтому на tvOS используем ту же нотацию.
public enum KeyboardCode {

    // MARK: - Буквы и цифры

    public static let letters: [String] = (Unicode.Scalar("a").value...Unicode.Scalar("z").value).compactMap { scalar in
        guard let unicodeScalar = Unicode.Scalar(scalar) else { return nil }
        return "Key" + String(Character(unicodeScalar)).uppercased()
    }

    public static let digits: [String] = (0...9).map { "Digit\($0)" }

    public static let keypadDigits: [String] = (0...9).map { "Numpad\($0)" }

    // MARK: - Модификаторы и системные

    public static let shiftLeft = "ShiftLeft"
    public static let shiftRight = "ShiftRight"
    public static let controlLeft = "ControlLeft"
    public static let controlRight = "ControlRight"
    public static let altLeft = "AltLeft"
    public static let altRight = "AltRight"
    public static let metaLeft = "MetaLeft"
    public static let metaRight = "MetaRight"

    public static let enter = "Enter"
    public static let numpadEnter = "NumpadEnter"
    public static let escape = "Escape"
    public static let backspace = "Backspace"
    public static let tab = "Tab"
    public static let space = "Space"
    public static let capsLock = "CapsLock"

    public static let arrowUp = "ArrowUp"
    public static let arrowDown = "ArrowDown"
    public static let arrowLeft = "ArrowLeft"
    public static let arrowRight = "ArrowRight"

    public static let home = "Home"
    public static let end = "End"
    public static let pageUp = "PageUp"
    public static let pageDown = "PageDown"
    public static let insert = "Insert"
    public static let delete = "Delete"

    public static let functionKeys: [String] = (1...12).map { "F\($0)" }

    // MARK: - Пунктуация (часто нужная в играх)

    public static let punctuation: [Character: String] = [
        " ": "Space",
        "-": "Minus",
        "=": "Equal",
        "[": "BracketLeft",
        "]": "BracketRight",
        "\\": "Backslash",
        ";": "Semicolon",
        "'": "Quote",
        "`": "Backquote",
        ",": "Comma",
        ".": "Period",
        "/": "Slash"
    ]

    /// Код для печатного символа; `nil`, если символ не имеет отдельного кода
    /// (тогда текст отправляется через `unicode_input`).
    public static func code(for character: Character) -> String? {
        if character.isASCII {
            let lowered = Character(character.lowercased())
            if lowered >= "a" && lowered <= "z" {
                return "Key" + String(lowered).uppercased()
            }
            if lowered >= "0" && lowered <= "9" {
                return "Digit" + String(lowered)
            }
            if let shifted = punctuation[character] {
                return shifted
            }
            // Символ набирается с Shift ("!" → "1", "{" → "["): отдаём код
            // базовой клавиши — рекурсия упирается в букву/цифру/пунктуацию.
            let equivalent = shiftedEquivalent(character)
            if equivalent != character {
                return code(for: equivalent)
            }
        }
        return nil
    }

    /// Для символов, которые на клавиатуре набираются с Shift (`!`, `@`, ...),
    /// возвращаем «базовую» клавишу — играм обычно важен именно физический код.
    private static func shiftedEquivalent(_ character: Character) -> Character {
        switch character {
        case "!": return "1"
        case "@": return "2"
        case "#": return "3"
        case "$": return "4"
        case "%": return "5"
        case "^": return "6"
        case "&": return "7"
        case "*": return "8"
        case "(": return "9"
        case ")": return "0"
        case "_": return "-"
        case "+": return "="
        case "{": return "["
        case "}": return "]"
        case "|": return "\\"
        case ":": return ";"
        case "\"": return "'"
        case "~": return "`"
        case "<": return ","
        case ">": return "."
        case "?": return "/"
        default: return character
        }
    }
}

/// Соответствие «физическая клавиша ↔ модификаторы» для ввода текста на tvOS:
/// системная клавиатура даёт символ, а серверу нужен `code` + `shiftKey`.
public struct KeyPress: Equatable {
    public let code: String
    public let modifiers: KeyModifiers

    public init(code: String, modifiers: KeyModifiers = []) {
        self.code = code
        self.modifiers = modifiers
    }

    /// Преобразует символ в `keydown`-сообщение.
    public var keydown: InputMessage {
        .key(.keydown, code: code, modifiers: modifiers)
    }

    public var keyup: InputMessage {
        .key(.keyup, code: code, modifiers: modifiers)
    }

    /// Собирает нажатие из символа: если символ набирается с Shift,
    /// выставляем модификатор (см. `cg/d.java` — там модификаторы всегда false,
    /// но для текстового ввода на tvOS Shift нужен, чтобы игра получила регистр).
    public static func from(character: Character) -> KeyPress? {
        let needsShift = character.isUppercase || shiftedCharacters.contains(character)
        if let code = KeyboardCode.code(for: character) {
            return KeyPress(code: code, modifiers: needsShift ? [.shift] : [])
        }
        return nil
    }

    private static let shiftedCharacters: Set<Character> = [
        "!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "_", "+",
        "{", "}", "|", ":", "\"", "~", "<", ">", "?"
    ]
}