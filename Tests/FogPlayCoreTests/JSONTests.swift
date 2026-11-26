import XCTest
@testable import FogPlayCore

final class JSONTests: XCTestCase {

    func testSerializePreservesKeyOrder() {
        let json = JSON.object([
            ("id", .string("enabled")),
            ("client_hash", .string("sess1abcde"))
        ])
        XCTAssertEqual(json.serialize(), "{\"id\":\"enabled\",\"client_hash\":\"sess1abcde\"}")
    }

    func testDoubleFormattingMatchesAndroid() {
        // Java JSONObject пишет Double через String.valueOf → "0.0", "-1.0".
        XCTAssertEqual(JSON.double(0).serialize(), "0.0")
        XCTAssertEqual(JSON.double(-1).serialize(), "-1.0")
        XCTAssertEqual(JSON.double(0.5).serialize(), "0.5")
        XCTAssertEqual(JSON.double(1).serialize(), "1.0")
    }

    func testRoundTrip() {
        let text = "{\"id\":\"gamepad\",\"index\":0,\"isPS\":false,\"state\":{\"buttons\":[1,0],\"axes\":[0.0,-1.0],\"rightTrigger\":0.0,\"leftTrigger\":0.0}}"
        let parsed = try? JSONParser.parse(text)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?["id"]?.stringValue, "gamepad")
        XCTAssertEqual(parsed?["index"]?.intValue, 0)
        XCTAssertEqual(parsed?["isPS"]?.boolValue, false)
        XCTAssertEqual(parsed?["state"]?["buttons"]?.arrayValue?.count, 2)
        XCTAssertEqual(parsed?["state"]?["axes"]?.arrayValue?[1].doubleValue, -1.0)
        XCTAssertEqual(parsed?.serialize(), text)
    }

    func testStringEscaping() {
        let json = JSON.string("a\"b\\c\nd\te")
        XCTAssertEqual(json.serialize(), "\"a\\\"b\\\\c\\nd\\te\"")
        let parsed = try? JSONParser.parse(json.serialize())
        XCTAssertEqual(parsed?.stringValue, "a\"b\\c\nd\te")
    }

    func testParseErrors() {
        XCTAssertThrowsError(try JSONParser.parse("{\"a\":"))
        XCTAssertThrowsError(try JSONParser.parse("{\"a\" 1}"))
        XCTAssertThrowsError(try JSONParser.parse("[1,2"))
        XCTAssertNoThrow(try JSONParser.parse("[]"))
        XCTAssertNoThrow(try JSONParser.parse("{}"))
    }

    func testUnicodeEscape() {
        let parsed = try? JSONParser.parse("\"\\u0041\"")
        XCTAssertEqual(parsed?.stringValue, "A")
    }
}