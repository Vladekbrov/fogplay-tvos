import XCTest
@testable import FogPlayCore

final class StompFrameTests: XCTestCase {

    // MARK: - Кодирование (побайтовое соответствие bi/c.java:a())

    func testEncodeConnectFrame() {
        let frame = StompFrame(command: "CONNECT", headers: [
            StompHeader(name: "accept-version", value: "1.1,1.2"),
            StompHeader(name: "heart-beat", value: "30000,30000")
        ], body: nil)

        XCTAssertEqual(
            StompCodec.encode(frame),
            "CONNECT\naccept-version:1.1,1.2\nheart-beat:30000,30000\n\n\u{0000}"
        )
    }

    func testEncodeSendFrameWithBody() {
        let frame = StompFrame(command: "SEND", headers: [
            StompHeader(name: "destination", value: "/topic/sess1/server"),
            StompHeader(name: "content-type", value: "application/json"),
            StompHeader(name: "client-hash", value: "sess1abcde")
        ], body: "{\"id\":\"enabled\",\"client_hash\":\"sess1abcde\"}")

        XCTAssertEqual(
            StompCodec.encode(frame),
            "SEND\ndestination:/topic/sess1/server\ncontent-type:application/json\n"
            + "client-hash:sess1abcde\n\n{\"id\":\"enabled\",\"client_hash\":\"sess1abcde\"}\u{0000}"
        )
    }

    // MARK: - Разбор

    func testDecodeSendFrame() {
        let text = "SEND\ndestination:/topic/a\ncontent-type:application/json\n\n{\"id\":\"x\"}\u{0000}"
        let frame = StompCodec.decode(text)
        XCTAssertEqual(frame?.command, "SEND")
        XCTAssertEqual(frame?.header("Destination"), "/topic/a")
        XCTAssertEqual(frame?.header("CONTENT-TYPE"), "application/json")
        XCTAssertEqual(frame?.body, "{\"id\":\"x\"}")
    }

    func testDecodeConnectedFrameWithoutBody() {
        let frame = StompCodec.decode("CONNECTED\nversion:1.2\nheart-beat:0,0\n\n\u{0000}")
        XCTAssertEqual(frame?.command, "CONNECTED")
        XCTAssertEqual(frame?.header("version"), "1.2")
        XCTAssertEqual(frame?.body, "")
    }

    func testDecodeUnescapesHeaderValues() {
        XCTAssertEqual(StompCodec.unescapeHeaderValue("a\\cb"), "a:b")
        XCTAssertEqual(StompCodec.unescapeHeaderValue("a\\\\b"), "a\\b")
        XCTAssertEqual(StompCodec.unescapeHeaderValue("a\\nb"), "a\nb")

        let frame = StompCodec.decode("MESSAGE\ndestination:/topic/a\\cb\n\nx\u{0000}")
        XCTAssertEqual(frame?.header("destination"), "/topic/a:b")
    }

    func testIncompleteFrameReturnsNil() {
        XCTAssertNil(StompCodec.decode("SEND\ndestination:/topic/a\n\n{\"id\":"))
    }

    // MARK: - Инкрементальный парсер

    func testParserHandlesSplitFrames() {
        let parser = StompFrameParser()
        XCTAssertTrue(parser.append("CONNECTED\nversion:1.2\n").isEmpty)
        let events = parser.append("\n\u{0000}")
        XCTAssertEqual(events.count, 1)
        guard case .frame(let frame)? = events.first else { return XCTFail("expected frame") }
        XCTAssertEqual(frame.command, "CONNECTED")
    }

    func testParserHandlesMultipleFramesInOneChunk() {
        let parser = StompFrameParser()
        let events = parser.append(
            "MESSAGE\n\n{\"id\":\"init\"}\u{0000}MESSAGE\n\n{\"id\":\"offer\"}\u{0000}"
        )
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.compactMap { event -> String? in
            if case .frame(let frame) = event { return frame.body }
            return nil
        }, ["{\"id\":\"init\"}", "{\"id\":\"offer\"}"])
    }

    func testParserTreatsLoneNewlineAsHeartbeat() {
        let parser = StompFrameParser()
        let events = parser.append("\n")
        XCTAssertEqual(events, [.heartbeat])
    }

    func testParserHeartbeatBetweenFrames() {
        let parser = StompFrameParser()
        let events = parser.append("MESSAGE\n\na\u{0000}\nMESSAGE\n\nb\u{0000}")
        XCTAssertEqual(events.count, 3)
        XCTAssertEqual(events[1], .heartbeat)
    }

    func testParserKeepsBodyNewlinesIntact() {
        let parser = StompFrameParser()
        let events = parser.append("SEND\n\nline1\nline2\n\u{0000}")
        XCTAssertEqual(events.count, 1)
        if case .frame(let frame) = events[0] {
            XCTAssertEqual(frame.body, "line1\nline2\n")
        } else {
            XCTFail("expected frame")
        }
    }
}