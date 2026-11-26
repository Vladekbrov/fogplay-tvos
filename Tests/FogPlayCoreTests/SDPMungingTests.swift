import XCTest
@testable import FogPlayCore

final class SDPMungingTests: XCTestCase {

    private let sdp = [
        "v=0",
        "o=- 4611731400430051336 2 IN IP4 127.0.0.1",
        "s=-",
        "t=0 0",
        "a=group:BUNDLE 0 1",
        "m=audio 9 UDP/TLS/RTP/SAVPF 111 103 104",
        "c=IN IP4 0.0.0.0",
        "a=rtpmap:111 opus/48000/2",
        "a=rtpmap:103 ISAC/16000",
        "a=rtpmap:104 ISAC/32000",
        "m=video 9 UDP/TLS/RTP/SAVPF 96 97 98 35 100 102",
        "c=IN IP4 0.0.0.0",
        "a=rtpmap:96 VP8/90000",
        "a=rtpmap:97 rtx/90000",
        "a=rtpmap:98 H264/90000",
        "a=rtpmap:35 H265/90000",
        "a=rtpmap:100 VP9/90000",
        "a=rtpmap:102 H265/90000",
        "a=extmap:5 http://www.ietf.org/id/draft-holmer-rmcat-transport-wide-cc-extensions-01",
        "a=extmap:6 urn:3gpp:video-orientation"
    ].joined(separator: "\r\n") + "\r\n"

    func testPreferCodecMovesPayloadTypesToFront() {
        let munged = SDPMunging.preferCodec(sdp, "H265")
        let lines = munged.components(separatedBy: "\r\n")

        let videoLine = lines.first { $0.hasPrefix("m=video ") }
        XCTAssertEqual(videoLine, "m=video 9 UDP/TLS/RTP/SAVPF 35 102 96 97 98 100")

        // Остальные строки не тронуты, хвостовой разделитель сохранён (z.java: l(..., true)).
        XCTAssertTrue(munged.hasSuffix("a=extmap:6 urn:3gpp:video-orientation\r\n"))
        XCTAssertEqual(lines.filter { $0.hasPrefix("a=rtpmap:35 ") }.count, 1)
    }

    func testPreferCodecInAudioMovesPayloadTypesToFront() {
        // lh/v.java:91 — m(sdp, "ISAC", true): флаг выбирает секцию audio,
        // операция — поднять PT кодека в начало m-line (не удалить).
        let munged = SDPMunging.preferCodec(sdp, "ISAC", audio: true)
        let audioLine = munged.components(separatedBy: "\r\n").first { $0.hasPrefix("m=audio ") }
        XCTAssertEqual(audioLine, "m=audio 9 UDP/TLS/RTP/SAVPF 103 104 111")
    }

    func testUnknownCodecLeavesSDPUntouched() {
        XCTAssertEqual(SDPMunging.preferCodec(sdp, "AV1"), sdp)
        XCTAssertEqual(SDPMunging.preferCodec(sdp, "AV1", audio: true), sdp)
    }

    func testMissingMediaLineLeavesSDPUntouched() {
        let audioOnly = "v=0\r\ns=-\r\nt=0 0\r\n"
        XCTAssertEqual(SDPMunging.preferCodec(audioOnly, "H265"), audioOnly)
    }

    func testStripExtmapRemovesOnlyMatchingLines() {
        let stripped = SDPMunging.stripExtmap(sdp, id: 5)
        let lines = stripped.components(separatedBy: "\r\n")
        XCTAssertNil(lines.first { $0.hasPrefix("a=extmap:5") })
        XCTAssertEqual(lines.filter { $0.hasPrefix("a=extmap:") }.count, 1)
        XCTAssertTrue(lines.contains("a=extmap:6 urn:3gpp:video-orientation"))
        // Порядок и хвостовой \r\n сохранены (lh/v.java: case 10).
        XCTAssertTrue(stripped.hasSuffix("\r\n"))
    }

    func testPayloadTypeParserMatchesRtpmapVariants() {
        XCTAssertEqual(SDPMunging.preferCodec("v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96 35\r\na=rtpmap:96 VP8/90000\r\na=rtpmap:35 H265/90000\r\n", "H265")
            .contains("m=video 9 UDP/TLS/RTP/SAVPF 35 96"), true)
        // "(/\d+)+" — один или несколько повторов
        XCTAssertEqual(SDPMunging.preferCodec("v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96 35\r\na=rtpmap:96 VP8/90000\r\na=rtpmap:35 H265/90000/2\r\n", "H265")
            .contains("m=video 9 UDP/TLS/RTP/SAVPF 35 96"), true)
        // Лишний мусор после кодека не матчится
        XCTAssertEqual(SDPMunging.preferCodec("v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96 35\r\na=rtpmap:35 H265x/90000\r\n", "H265"),
            "v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96 35\r\na=rtpmap:35 H265x/90000\r\n")
    }
}