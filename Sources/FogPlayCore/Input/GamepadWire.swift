import Foundation

/// Логическая кнопка геймпада и её индекс в wire-формате (`state.buttons[i]`).
///
/// Точный порт `ru.mts.fogplay.gamepad.LogicalControl`: индексы 0..17 и
/// «канонические» коды Android (`canonicalKeyCode`), которые используются,
/// когда кнопку нужно отправить как клавиатурное событие.
public enum GamepadButton: Int, CaseIterable {
    case south = 0
    case east = 1
    case west = 2
    case north = 3
    case l1 = 4
    case r1 = 5
    case l2 = 6
    case r2 = 7
    case select = 8
    case start = 9
    case l3 = 10
    case r3 = 11
    case dpadUp = 12
    case dpadDown = 13
    case dpadLeft = 14
    case dpadRight = 15
    case system = 16
    case touchpad = 17

    /// Android-код клавиши (`LogicalControl.canonicalKeyCode`).
    public var canonicalKeyCode: Int {
        switch self {
        case .south: return 96    // KEYCODE_BUTTON_A
        case .east: return 97     // KEYCODE_BUTTON_B
        case .west: return 99     // KEYCODE_BUTTON_X
        case .north: return 100   // KEYCODE_BUTTON_Y
        case .l1: return 102      // KEYCODE_BUTTON_L1
        case .r1: return 103      // KEYCODE_BUTTON_R1
        case .l2: return 104      // KEYCODE_BUTTON_L2
        case .r2: return 105      // KEYCODE_BUTTON_R2
        case .select: return 109  // KEYCODE_BUTTON_SELECT
        case .start: return 108   // KEYCODE_BUTTON_START
        case .l3: return 106      // KEYCODE_BUTTON_L3
        case .r3: return 107      // KEYCODE_BUTTON_R3
        case .dpadUp: return 19   // KEYCODE_DPAD_UP
        case .dpadDown: return 20 // KEYCODE_DPAD_DOWN
        case .dpadLeft: return 21 // KEYCODE_DPAD_LEFT
        case .dpadRight: return 22// KEYCODE_DPAD_RIGHT
        case .system: return 110  // KEYCODE_BUTTON_MODE
        case .touchpad: return 203
        }
    }
}

/// Оси геймпада и их индекс в `state.axes[i]` (`LogicalAxis`):
/// LEFT_X, LEFT_Y, RIGHT_X, RIGHT_Y (+ триггеры и DPAD отдельно).
public enum GamepadAxis: Int, CaseIterable {
    case leftX = 0
    case leftY = 1
    case rightX = 2
    case rightY = 3
}

/// Состояние геймпада в wire-формате (`ru.mts.remoteplay.input.e`):
/// 4 оси типа Double, 18 кнопок типа Int (0/1) и два триггера типа Double.
public struct GamepadState: Equatable {
    /// Оси: [leftX, leftY, rightX, rightY], диапазон -1.0...1.0.
    public var axes: [Double]
    /// Кнопки: 18 элементов, 0 — отпущена, 1 — нажата.
    public var buttons: [Int]
    public var rightTrigger: Double
    public var leftTrigger: Double

    public static let axisCount = 4
    public static let buttonCount = 18

    /// Нейтральное состояние (всё в нуле) — порт `e.a()`.
    public static var neutral: GamepadState {
        GamepadState(axes: Array(repeating: 0.0, count: axisCount),
                     buttons: Array(repeating: 0, count: buttonCount),
                     rightTrigger: 0.0,
                     leftTrigger: 0.0)
    }

    public init(axes: [Double], buttons: [Int], rightTrigger: Double, leftTrigger: Double) {
        self.axes = axes
        self.buttons = buttons
        self.rightTrigger = rightTrigger
        self.leftTrigger = leftTrigger
    }

    public init() { self = .neutral }

    public func isPressed(_ button: GamepadButton) -> Bool {
        guard button.rawValue < buttons.count else { return false }
        return buttons[button.rawValue] == 1
    }

    public mutating func set(_ button: GamepadButton, pressed: Bool) {
        guard button.rawValue < buttons.count else { return }
        buttons[button.rawValue] = pressed ? 1 : 0
    }

    public mutating func set(_ axis: GamepadAxis, value: Double) {
        guard axis.rawValue < axes.count else { return }
        axes[axis.rawValue] = value
    }

    public func axis(_ axis: GamepadAxis) -> Double {
        guard axis.rawValue < axes.count else { return 0.0 }
        return axes[axis.rawValue]
    }
}

/// Wire-сообщение геймпада (`cg.d.i`):
/// ```json
/// {"id":"gamepad","index":N,"isPS":bool,
///  "state":{"buttons":[...],"axes":[...],"rightTrigger":d,"leftTrigger":d}}
/// ```
/// Порядок полей внутри `state` именно такой: buttons, axes, rightTrigger, leftTrigger.
public struct GamepadMessage {
    public var index: Int
    public var isPS: Bool
    public var state: GamepadState

    public init(index: Int, isPS: Bool, state: GamepadState) {
        self.index = index
        self.isPS = isPS
        self.state = state
    }

    public func json() -> JSON {
        .object([
            ("id", .string("gamepad")),
            ("index", .int(index)),
            ("isPS", .bool(isPS)),
            ("state", .object([
                ("buttons", .array(state.buttons.map { .int($0) })),
                ("axes", .array(state.axes.map { .double($0) })),
                ("rightTrigger", .double(state.rightTrigger)),
                ("leftTrigger", .double(state.leftTrigger))
            ]))
        ])
    }

    public func wireString() -> String {
        json().serialize()
    }
}