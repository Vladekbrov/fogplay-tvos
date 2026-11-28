import XCTest
@testable import FogPlayCore

final class SignalingMessagesTests: XCTestCase {

    // MARK: - Клиент → сервер

    func testInitWebRTCMessageOrder() {
        let message = ClientSignalingMessage.initWebRTC(
            clientHash: "sess1abcde",
            controlOnly: false,
            iceTransportPolicy: .all,
            gamepad: true,
            isPS: false
        )
        XCTAssertEqual(
            message.wireString(),
            "{\"id\":\"init_webrtc\",\"client_hash\":\"sess1abcde\",\"limit_fps\":60,"
            + "\"control_only\":false,\"iceTransportPolicy\":\"all\",\"gamepad\":true,\"isPS\":false}"
        )
    }

    func testInitWebRTCRelayPolicyAndOptionalFields() {
        let message = ClientSignalingMessage.initWebRTC(
            clientHash: "h", controlOnly: true, iceTransportPolicy: .relay,
            gamepad: nil, isPS: nil
        )
        // gamepad/isPS отсутствуют, если не заданы (lh/d0.java:b()).
        XCTAssertEqual(
            message.wireString(),
            "{\"id\":\"init_webrtc\",\"client_hash\":\"h\",\"limit_fps\":60,"
            + "\"control_only\":true,\"iceTransportPolicy\":\"relay\"}"
        )
    }

    func testEnabledMessage() {
        XCTAssertEqual(
            ClientSignalingMessage.enabled(clientHash: "sess1abcde").wireString(),
            "{\"id\":\"enabled\",\"client_hash\":\"sess1abcde\"}"
        )
    }

    func testAnswerMessageIsBase64WrappedJSON() {
        let sdp = "v=0\r\na=extmap:5 x\r\n"
        let message = ClientSignalingMessage.answer(sdp: sdp)
        let decoded = try? JSONParser.parse(message.wireString())
        XCTAssertEqual(decoded?["id"]?.stringValue, "answer")
        guard let data = decoded?["data"]?.stringValue,
              let bytes = Data(base64Encoded: data),
              let inner = String(data: bytes, encoding: .ascii) else {
            return XCTFail("answer data is not base64")
        }
        let innerJSON = try? JSONParser.parse(inner)
        XCTAssertEqual(innerJSON?["type"]?.stringValue, "answer")
        XCTAssertEqual(innerJSON?["sdp"]?.stringValue, sdp)
        // Стандартный base64 с padding (android.util.Base64, флаг NO_WRAP).
        XCTAssertEqual(data.count % 3 == 0 || data.count % 3 == 1 || data.count % 3 == 2, true)
    }

    func testIceCandidateMessageHasNoLineIndex() {
        let message = ClientSignalingMessage.iceCandidate(candidate: "candidate:1 1 UDP 1 10.0.0.1 5000 typ host")
        let decoded = try? JSONParser.parse(message.wireString())
        guard let data = decoded?["data"]?.stringValue,
              let bytes = Data(base64Encoded: data),
              let inner = String(data: bytes, encoding: .ascii) else {
            return XCTFail("ice_candidate data is not base64")
        }
        let innerJSON = try? JSONParser.parse(inner)
        XCTAssertEqual(innerJSON?["candidate"]?.stringValue, "candidate:1 1 UDP 1 10.0.0.1 5000 typ host")
        // В отличие от серверных кандидатов — без sdpMLineIndex (lh/v.java:11).
        XCTAssertNil(innerJSON?["sdpMLineIndex"])
    }

    // MARK: - Сервер → клиент

    func testParseInitWithDoubleWrapper() {
        // data — JSON-строка, элемент [0] которой — строка с массивом ICE
        // (lh/c0.java: new JSONArray(new JSONArray(data).getString(0))).
        let inner = "[{\"urls\":[\"stun:stun.l.google.com:19302\"],\"username\":\"u\",\"credential\":\"p\"}]"
        let data = "[" + JSON.string(inner).serialize() + "]"
        let message = "{\"id\":\"init\",\"data\":" + JSON.string(data).serialize() + "}"

        let parsed = try? ServerSignalingMessage.parse(message)
        guard case .init_(let servers)? = parsed else { return XCTFail("expected init") }
        XCTAssertEqual(servers.count, 1)
        XCTAssertEqual(servers[0].urls, ["stun:stun.l.google.com:19302"])
        XCTAssertEqual(servers[0].username, "u")
        XCTAssertEqual(servers[0].credential, "p")
    }

    func testParseInitAcceptsPlainArray() {
        let data = "[{\"urls\":\"turn:turn.mts.ru:3478\"}]"
        let message = "{\"id\":\"init\",\"data\":" + JSON.string(data).serialize() + "}"
        let parsed = try? ServerSignalingMessage.parse(message)
        guard case .init_(let servers)? = parsed else { return XCTFail("expected init") }
        XCTAssertEqual(servers[0].urls, ["turn:turn.mts.ru:3478"])
        XCTAssertNil(servers[0].username)
    }

    func testParseOffer() {
        let offer = "{\"type\":\"offer\",\"sdp\":\"v=0\\r\\nm=video 9 UDP/TLS/RTP/SAVPF 96\\r\\n\"}"
        let message = "{\"id\":\"offer\",\"data\":" + JSON.string(Data(offer.utf8).base64EncodedString()).serialize() + "}"

        let parsed = try? ServerSignalingMessage.parse(message)
        guard case .offer(let type, let sdp)? = parsed else { return XCTFail("expected offer") }
        XCTAssertEqual(type, "offer")
        XCTAssertEqual(sdp, "v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96\r\n")
    }

    func testParseCandidate() {
        let candidate = "{\"sdpMLineIndex\":0,\"candidate\":\"candidate:1 1 UDP 1 host typ srflx\"}"
        let message = "{\"id\":\"candidate\",\"data\":" + JSON.string(Data(candidate.utf8).base64EncodedString()).serialize() + "}"

        let parsed = try? ServerSignalingMessage.parse(message)
        guard case .candidate(let index, let sdp)? = parsed else { return XCTFail("expected candidate") }
        XCTAssertEqual(index, 0)
        XCTAssertEqual(sdp, "candidate:1 1 UDP 1 host typ srflx")
    }

    func testParseConnectionInfoAndUnknown() {
        let info = "{\"id\":\"connection_info\",\"data\":{\"status\":\"invalid_connections_existed\"}}"
        let parsed = try? ServerSignalingMessage.parse(info)
        guard case .connectionInfo(let status)? = parsed else { return XCTFail("expected connection_info") }
        XCTAssertEqual(status, "invalid_connections_existed")

        let unknown = try? ServerSignalingMessage.parse("{\"id\":\"whatever\",\"data\":\"1\"}")
        guard case .unknown(let id)? = unknown else { return XCTFail("expected unknown") }
        XCTAssertEqual(id, "whatever")
    }

    func testParseMalformedThrows() {
        XCTAssertThrowsError(try ServerSignalingMessage.parse("not json"))
        XCTAssertThrowsError(try ServerSignalingMessage.parse("{\"data\":\"x\"}"))
    }

    // MARK: - Пустой data не убивает сессию (Android lh/c0.java молча игнорирует)

    func testEmptyDataCandidateIsIgnored() {
        let parsed = try? ServerSignalingMessage.parse("{\"id\":\"candidate\",\"data\":\"\"}")
        guard case .ignored(let id, let reason)? = parsed else { return XCTFail("expected ignored, got \(String(describing: parsed))") }
        XCTAssertEqual(id, "candidate")
        XCTAssertTrue(reason.contains("end of candidates"))
    }

    func testMissingDataCandidateIsIgnored() {
        let parsed = try? ServerSignalingMessage.parse("{\"id\":\"candidate\"}")
        guard case .ignored(let id, _)? = parsed else { return XCTFail("expected ignored, got \(String(describing: parsed))") }
        XCTAssertEqual(id, "candidate")
    }

    func testEmptyDataOfferIsIgnored() {
        let parsed = try? ServerSignalingMessage.parse("{\"id\":\"offer\",\"data\":\"\"}")
        guard case .ignored(let id, _)? = parsed else { return XCTFail("expected ignored, got \(String(describing: parsed))") }
        XCTAssertEqual(id, "offer")
    }

    func testEmptyDataInitIsIgnored() {
        let parsed = try? ServerSignalingMessage.parse("{\"id\":\"init\",\"data\":\"\"}")
        guard case .ignored(let id, _)? = parsed else { return XCTFail("expected ignored, got \(String(describing: parsed))") }
        XCTAssertEqual(id, "init")
    }

    func testOfferWithoutDataKeyIsIgnored() {
        let parsed = try? ServerSignalingMessage.parse("{\"id\":\"offer\"}")
        guard case .ignored(let id, _)? = parsed else { return XCTFail("expected ignored, got \(String(describing: parsed))") }
        XCTAssertEqual(id, "offer")
    }
}