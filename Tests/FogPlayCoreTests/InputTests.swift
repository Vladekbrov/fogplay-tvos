import XCTest
@testable import FogPlayCore

final class GamepadWireTests: XCTestCase {

    func testGamepadWireFormat() {
        var state = GamepadState.neutral
        state.set(.south, pressed: true)
        state.set(.dpadUp, pressed: true)
        state.set(.leftX, value: -1)
        state.set(.leftY, value: 1)
        state.rightTrigger = 0.5

        let message = GamepadMessage(index: 0, isPS: false, state: state)
        XCTAssertEqual(
            message.wireString(),
            "{\"id\":\"gamepad\",\"index\":0,\"isPS\":false,\"state\":{\"buttons\":[1,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0],"
            + "\"axes\":[-1.0,1.0,0.0,0.0],\"rightTrigger\":0.5,\"leftTrigger\":0.0}}"
        )
    }

    func testGamepadButtonIndicesMatchLogicalControl() {
        XCTAssertEqual(GamepadButton.south.rawValue, 0)
        XCTAssertEqual(GamepadButton.south.canonicalKeyCode, 96)
        XCTAssertEqual(GamepadButton.north.canonicalKeyCode, 100)
        XCTAssertEqual(GamepadButton.dpadUp.rawValue, 12)
        XCTAssertEqual(GamepadButton.dpadUp.canonicalKeyCode, 19)
        XCTAssertEqual(GamepadButton.touchpad.rawValue, 17)
        XCTAssertEqual(GamepadButton.allCases.count, 18)
    }

    func testNeutralState() {
        let state = GamepadState.neutral
        XCTAssertEqual(state.axes, [0, 0, 0, 0])
        XCTAssertEqual(state.buttons, Array(repeating: 0, count: 18))
        XCTAssertEqual(state.rightTrigger, 0)
        XCTAssertEqual(state.leftTrigger, 0)
    }
}

final class InputMessageTests: XCTestCase {

    func testKeydownWrapper() {
        let message = InputMessage.key(.keydown, code: "Backspace", modifiers: [])
        XCTAssertEqual(
            message.wireString(),
            "{\"id\":\"keydown\",\"data\":{\"code\":\"Backspace\",\"ctrlKey\":false,\"shiftKey\":false,\"altKey\":false}}"
        )
    }

    func testMouseButtons() {
        XCTAssertEqual(InputMessage.mouseButton(.mousedown, button: .right).wireString(),
                       "{\"id\":\"mousedown\",\"data\":{\"button\":2}}")
        XCTAssertEqual(InputMessage.mouseButton(.mouseup, button: .left).wireString(),
                       "{\"id\":\"mouseup\",\"data\":{\"button\":0}}")
    }

    func testMouseMoveFieldOrder() {
        let message = InputMessage.mouseMove(frameWidth: 1920, frameHeight: 1080, x: 100, y: 200,
                                             screenWidth: 1920, screenHeight: 1080)
        // Порядок полей как в cg.d.G: width, height, frameWidth, frameHeight, x, y, controls_type
        XCTAssertEqual(
            message.wireString(),
            "{\"id\":\"mousemove\",\"data\":{\"width\":1920,\"height\":1080,\"frameWidth\":1920,"
            + "\"frameHeight\":1080,\"x\":100,\"y\":200,\"controls_type\":\"default\"}}"
        )
    }

    func testMouseWheel() {
        XCTAssertEqual(InputMessage.mouseWheel(dy: -1).wireString(),
                       "{\"id\":\"mousewheel\",\"data\":{\"dy\":-1}}")
    }

    func testUnicodeInputIsBase64UTF16LE() {
        let message = InputMessage.unicodeInput("Ab")
        let json = try? JSONParser.parse(message.wireString())
        guard let input = json?["data"]?["input"]?.stringValue else { return XCTFail("no input") }
        XCTAssertEqual(input, Data("Ab".utf16.flatMap { [UInt8($0 & 0xFF), UInt8(($0 >> 8) & 0xFF)] }).base64EncodedString())
    }

    func testKeyboardLocaleRequestIsNotWrapped() {
        XCTAssertEqual(InputMessage.keyboardLocaleInfoRequest.wireString(),
                       "{\"id\":\"keyboard_locale_info_request\"}")
    }

    func testPingPong() {
        let ping = DataChannelMessage.parse("{\"id\":\"ping\",\"ts\":12345}")
        guard case .ping(let timestamp)? = ping else { return XCTFail("expected ping") }
        XCTAssertEqual(timestamp, 12345)
        XCTAssertEqual(DataChannelMessage.pong(for: ping!)?.json()?.serialize(),
                       "{\"id\":\"pong\",\"ts\":12345}")
    }

    func testStatsParsing() {
        let stats = DataChannelMessage.parse("{\"id\":\"stats\",\"fps\":60,\"preset\":\"1080p\",\"resolutions\":[[1920,1080],[1280,720]],\"encodefull\":0.5,\"gpu_usage\":0.1}")
        guard case .stats(let fps, let preset, let resolutions, let encodeFull, let gpu)? = stats else {
            return XCTFail("expected stats")
        }
        XCTAssertEqual(fps, 60)
        XCTAssertEqual(preset, "1080p")
        XCTAssertEqual(resolutions.count, 2)
        XCTAssertEqual(resolutions[0].0, 1920)
        XCTAssertEqual(encodeFull, 0.5)
        XCTAssertEqual(gpu, 0.1)
    }

    func testGamepadNotificationParsing() {
        let notification = DataChannelMessage.parse("{\"id\":\"gamepad_notification\",\"index\":0,\"large_motor\":0.5,\"small_motor\":0.2}")
        guard case .gamepadNotification(let index, let large, let small)? = notification else {
            return XCTFail("expected gamepad_notification")
        }
        XCTAssertEqual(index, 0)
        XCTAssertEqual(large, 0.5)
        XCTAssertEqual(small, 0.2)
    }
}

final class KeyCodeTests: XCTestCase {

    func testCodeForCharacter() {
        XCTAssertEqual(KeyboardCode.code(for: "a"), "KeyA")
        XCTAssertEqual(KeyboardCode.code(for: "Z"), "KeyZ")
        XCTAssertEqual(KeyboardCode.code(for: "5"), "Digit5")
        XCTAssertEqual(KeyboardCode.code(for: " "), "Space")
        XCTAssertEqual(KeyboardCode.code(for: "!"), "Digit1")
        XCTAssertEqual(KeyboardCode.code(for: "Я"), nil)
    }

    func testKeyPressFromCharacter() {
        let upper = KeyPress.from(character: "A")
        XCTAssertEqual(upper?.code, "KeyA")
        XCTAssertEqual(upper?.modifiers, [.shift])

        let lower = KeyPress.from(character: "a")
        XCTAssertEqual(lower?.modifiers, [])

        let digit = KeyPress.from(character: "!")
        XCTAssertEqual(digit?.code, "Digit1")
        XCTAssertEqual(digit?.modifiers, [.shift])
    }
}