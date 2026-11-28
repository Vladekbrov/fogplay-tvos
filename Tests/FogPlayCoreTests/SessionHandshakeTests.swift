import XCTest
@testable import FogPlayCore

// MARK: - Фейки транспорта и WebRTC

private struct SentFrame {
    let destination: String
    let body: String
    let headers: [StompHeader]
}

private final class FakeStompChannel: StompChannel {
    weak var delegate: StompChannelDelegate?
    private(set) var connectCount = 0
    private(set) var disconnectCount = 0
    private(set) var sent: [SentFrame] = []
    private(set) var subscriptions: [(destination: String, id: String)] = []

    func connect() {
        connectCount += 1
        delegate?.stompChannelDidConnect(self)
    }

    func disconnect() {
        disconnectCount += 1
        delegate?.stompChannel(self, didDisconnectWithError: nil)
    }

    func subscribe(destination: String, id: String) {
        subscriptions.append((destination: destination, id: id))
    }

    func send(destination: String, body: String, additionalHeaders: [StompHeader]) {
        sent.append(SentFrame(destination: destination, body: body, headers: additionalHeaders))
    }

    /// Симуляция серверного MESSAGE-кадра.
    func receive(body: String) {
        delegate?.stompChannel(self, didReceiveFrame: StompFrame(
            command: "MESSAGE",
            headers: [StompHeader(name: "destination", value: "/topic/test/client")],
            body: body
        ))
    }

    func receiveFrame(command: String, body: String?) {
        delegate?.stompChannel(self, didReceiveFrame: StompFrame(
            command: command,
            headers: [],
            body: body
        ))
    }
}

private final class FakeRTCClient: RTCClient {
    weak var delegate: RTCClientDelegate?
    private(set) var configuredServers: [IceServer]?
    private(set) var configuredPolicy: IceTransportPolicy?
    private(set) var remoteDescription: String?
    private(set) var addedCandidates: [RemoteIceCandidate] = []
    private(set) var localDescription: String?
    private(set) var sentData: [String] = []
    private(set) var closed = false

    func configure(iceServers: [IceServer], iceTransportPolicy: IceTransportPolicy) {
        configuredServers = iceServers
        configuredPolicy = iceTransportPolicy
    }

    func setRemoteDescription(_ sdp: String) { remoteDescription = sdp }

    func addRemoteCandidate(_ candidate: RemoteIceCandidate) { addedCandidates.append(candidate) }

    func setLocalDescription(_ sdp: String) { localDescription = sdp }

    func sendData(_ text: String) { sentData.append(text) }

    func close() { closed = true }

    // Симуляция событий WebRTC
    func simulateLocalAnswer(_ sdp: String) {
        delegate?.rtcClient(self, didCreateLocalDescription: sdp)
    }

    func simulateLocalCandidate(_ sdp: String, index: Int = 0) {
        delegate?.rtcClient(self, didGenerateLocalCandidate: RemoteIceCandidate(sdp: sdp, sdpMLineIndex: index))
    }

    func receiveData(_ text: String) {
        delegate?.rtcClient(self, didReceiveDataMessage: text)
    }
}

// MARK: - Тесты

final class SessionHandshakeTests: XCTestCase {

    private var stomp: FakeStompChannel!
    private var rtc: FakeRTCClient!
    private var session: RemotePlaySession!

    override func setUp() {
        super.setUp()
        stomp = FakeStompChannel()
        rtc = FakeRTCClient()
        session = RemotePlaySession(
            options: .init(sessionId: "sess1", controlOnly: false, relayOnly: false,
                           gamepad: true, isPS: false),
            stomp: stomp,
            rtc: rtc,
            clientHashOverride: "sess1abcde"
        )
    }

    private func serverInitMessage() -> String {
        let ice = "[{\"urls\":[\"stun:stun.mts.ru:3478\"],\"username\":\"u\",\"credential\":\"p\"}]"
        let wrapped = "[" + JSON.string(ice).serialize() + "]"
        return "{\"id\":\"init\",\"data\":" + JSON.string(wrapped).serialize() + "}"
    }

    private func serverOfferMessage(sdp: String) -> String {
        let offer = "{\"type\":\"offer\",\"sdp\":\"" + sdp.replacingOccurrences(of: "\r\n", with: "\\r\\n") + "\"}"
        let base64 = Data(offer.utf8).base64EncodedString()
        return "{\"id\":\"offer\",\"data\":" + JSON.string(base64).serialize() + "}"
    }

    private func serverCandidateMessage(_ candidate: String, index: Int) -> String {
        let json = "{\"sdpMLineIndex\":\(index),\"candidate\":\"" + candidate + "\"}"
        let base64 = Data(json.utf8).base64EncodedString()
        return "{\"id\":\"candidate\",\"data\":" + JSON.string(base64).serialize() + "}"
    }

    // MARK: Хендшейк

    func testConnectSubscribesAndSendsEnabled() {
        session.start()

        XCTAssertEqual(stomp.connectCount, 1)
        XCTAssertEqual(session.state, .connected)
        XCTAssertEqual(stomp.subscriptions.count, 1)
        XCTAssertEqual(stomp.subscriptions[0].destination, "/topic/sess1abcde/client")

        XCTAssertEqual(stomp.sent.count, 1)
        XCTAssertEqual(stomp.sent[0].destination, "/topic/sess1/server")
        XCTAssertEqual(stomp.sent[0].body, "{\"id\":\"enabled\",\"client_hash\":\"sess1abcde\"}")
        XCTAssertEqual(stomp.sent[0].headers.first { $0.name == "content-type" }?.value, "application/json")
        XCTAssertEqual(stomp.sent[0].headers.first { $0.name == "client-hash" }?.value, "sess1abcde")
    }

    func testInitConfiguresRTCAndSendsInitWebRTC() {
        session.start()
        stomp.receive(body: serverInitMessage())

        XCTAssertEqual(rtc.configuredServers?.count, 1)
        XCTAssertEqual(rtc.configuredServers?[0].urls, ["stun:stun.mts.ru:3478"])
        XCTAssertEqual(rtc.configuredPolicy, .all)

        XCTAssertEqual(stomp.sent.count, 2)
        XCTAssertEqual(
            stomp.sent[1].body,
            "{\"id\":\"init_webrtc\",\"client_hash\":\"sess1abcde\",\"limit_fps\":60,"
            + "\"control_only\":false,\"iceTransportPolicy\":\"all\",\"gamepad\":true,\"isPS\":false}"
        )
        XCTAssertEqual(session.state, .negotiating)
    }

    func testCandidatesBeforeOfferAreBuffered() {
        session.start()
        stomp.receive(body: serverInitMessage())
        stomp.receive(body: serverCandidateMessage("candidate:early", index: 0))

        XCTAssertTrue(rtc.addedCandidates.isEmpty, "кандидат до offer должен буферизоваться")

        let offerSDP = "v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96 35\r\na=rtpmap:96 H264/90000\r\na=rtpmap:35 H265/90000\r\n"
        stomp.receive(body: serverOfferMessage(sdp: offerSDP))

        XCTAssertEqual(rtc.remoteDescription, offerSDP)
        XCTAssertEqual(rtc.addedCandidates.map { $0.sdp }, ["candidate:early"])
    }

    func testAnswerIsMungedStrippedAndBase64Wrapped() {
        session.start()
        stomp.receive(body: serverInitMessage())
        stomp.receive(body: serverOfferMessage(sdp: "v=0\r\n"))

        let rawAnswer = [
            "v=0",
            "m=video 9 UDP/TLS/RTP/SAVPF 96 98 35",
            "a=rtpmap:96 H264/90000",
            "a=rtpmap:98 VP8/90000",
            "a=rtpmap:35 H265/90000",
            "a=extmap:5 http://example/cc",
            "a=extmap:6 urn:3gpp:video-orientation"
        ].joined(separator: "\r\n") + "\r\n"

        rtc.simulateLocalAnswer(rawAnswer)

        // 1. setLocalDescription получил промангенный SDP (H265 в начало m=video).
        let expectedLocal = [
            "v=0",
            "m=video 9 UDP/TLS/RTP/SAVPF 35 96 98",
            "a=rtpmap:96 H264/90000",
            "a=rtpmap:98 VP8/90000",
            "a=rtpmap:35 H265/90000",
            "a=extmap:5 http://example/cc",
            "a=extmap:6 urn:3gpp:video-orientation"
        ].joined(separator: "\r\n") + "\r\n"
        XCTAssertEqual(rtc.localDescription, expectedLocal)

        // 2. В answer ушёл SDP без a=extmap:5, в base64.
        let answer = stomp.sent.last { $0.body.contains("\"id\":\"answer\"") }
        XCTAssertNotNil(answer)
        let answerJSON = try? JSONParser.parse(answer!.body)
        XCTAssertEqual(answerJSON?["id"]?.stringValue, "answer")
        guard let data = answerJSON?["data"]?.stringValue,
              let bytes = Data(base64Encoded: data),
              let inner = String(data: bytes, encoding: .ascii) else {
            return XCTFail("answer data not base64")
        }
        let innerJSON = try? JSONParser.parse(inner)
        XCTAssertEqual(innerJSON?["type"]?.stringValue, "answer")
        let sentSDP = innerJSON?["sdp"]?.stringValue ?? ""
        XCTAssertFalse(sentSDP.contains("a=extmap:5"))
        XCTAssertTrue(sentSDP.contains("a=extmap:6"))
        XCTAssertTrue(sentSDP.contains("m=video 9 UDP/TLS/RTP/SAVPF 35 96 98"))

        XCTAssertEqual(session.state, .streaming)
    }

    func testLocalCandidateIsSentWithoutLineIndex() {
        session.start()
        stomp.receive(body: serverInitMessage())
        stomp.receive(body: serverOfferMessage(sdp: "v=0\r\n"))
        rtc.simulateLocalCandidate("candidate:local 1 udp", index: 0)

        let sent = stomp.sent.last { $0.body.contains("\"id\":\"ice_candidate\"") }
        XCTAssertNotNil(sent)
        let json = try? JSONParser.parse(sent!.body)
        guard let data = json?["data"]?.stringValue,
              let bytes = Data(base64Encoded: data),
              let inner = String(data: bytes, encoding: .ascii) else {
            return XCTFail("ice_candidate data not base64")
        }
        let innerJSON = try? JSONParser.parse(inner)
        XCTAssertEqual(innerJSON?["candidate"]?.stringValue, "candidate:local 1 udp")
        XCTAssertNil(innerJSON?["sdpMLineIndex"])
    }

    func testDataChannelPingIsAnsweredWithPong() {
        session.start()
        stomp.receive(body: serverInitMessage())
        stomp.receive(body: serverOfferMessage(sdp: "v=0\r\n"))
        rtc.receiveData("{\"id\":\"ping\",\"ts\":777}")

        XCTAssertEqual(rtc.sentData, ["{\"id\":\"pong\",\"ts\":777}"])
    }

    func testGamepadInputGoesToDataChannel() {
        session.start()
        var state = GamepadState.neutral
        state.set(.east, pressed: true)
        session.send(gamepadState: state, index: 0, isPS: false)

        XCTAssertEqual(rtc.sentData.count, 1)
        XCTAssertTrue(rtc.sentData[0].hasPrefix("{\"id\":\"gamepad\""))
    }

    func testDisconnectClosesRTCAndStomp() {
        session.start()
        session.disconnect()

        XCTAssertTrue(rtc.closed)
        XCTAssertEqual(stomp.disconnectCount, 1)
        XCTAssertEqual(session.state, .finished)
    }

    func testMalformedServerMessageDoesNotFailSession() {
        // Android (lh/c0.java) на неразоборном сообщении только логирует
        // ошибку и keeps the connection alive - сессия не должна падать.
        session.start()
        stomp.receive(body: "not json")
        if case .failed(let reason) = session.state {
            XCTFail("malformed message must not fail the session, got: \(reason)")
        } else {
            XCTAssertEqual(session.state, .connected)
        }
    }

    func testStompErrorFrameFailsSession() {
        // Неразоборное сообщение не роняет сессию, но STOMP ERROR - роняет.
        session.start()
        stomp.receiveFrame(command: "ERROR", body: "server said no")
        if case .failed(let reason) = session.state {
            XCTAssertTrue(reason.contains("STOMP ERROR"))
        } else {
            XCTFail("expected failed state, got \(session.state)")
        }
    }

    func testEnabledIsSentOnlyOnce() {
        session.start()
        stomp.receive(body: serverInitMessage())
        stomp.receive(body: serverOfferMessage(sdp: "v=0\r\n"))
        XCTAssertEqual(stomp.sent.filter { $0.body.contains("\"id\":\"enabled\"") }.count, 1)
    }

    func testRelayOnlyPolicyPropagates() {
        session = RemotePlaySession(
            options: .init(sessionId: "sess1", controlOnly: true, relayOnly: true),
            stomp: stomp, rtc: rtc, clientHashOverride: "sess1abcde"
        )
        session.start()
        stomp.receive(body: serverInitMessage())

        XCTAssertEqual(rtc.configuredPolicy, .relay)
        XCTAssertTrue(stomp.sent[1].body.contains("\"iceTransportPolicy\":\"relay\""))
        XCTAssertTrue(stomp.sent[1].body.contains("\"control_only\":true"))
    }
}