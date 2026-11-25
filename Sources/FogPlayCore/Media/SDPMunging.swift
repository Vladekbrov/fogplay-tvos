import Foundation

/// Модификация SDP — точный порт `lh/z.java:m()` (метод `PCRTCClient`).
///
/// Android-клиент:
///  * при ответе вызывает `m(sdp, "ISAC", true)` — удалить ISAC из `m=audio`
///    (флаг `q` в `lh/z.java`, в декомпилированном коде никогда не выставляется
///    в `true`, поэтому по умолчанию выключено);
///  * затем `m(sdp, "H265", false)` — поднять payload-type'ы H265 в начало
///    `m=video`, чтобы сервер предпочёл H265;
///  * при отправке answer вырезает строки `a=extmap:5` (`lh/v.java`, case 10).
///
/// Разделитель строк — строго `\r\n`, как в Java-реализации.
public enum SDPMunging {

    /// Переносит payload-type'ы кодека `codec` в начало m-line раздела `video`.
    /// Если кодек не найден или m-line отсутствует — SDP возвращается без изменений.
    public static func preferCodec(_ sdp: String, _ codec: String) -> String {
        munge(sdp, codec: codec, audio: false)
    }

    /// Удаляет payload-type'ы кодека `codec` из m-line раздела `audio`.
    public static func removeCodec(_ sdp: String, _ codec: String) -> String {
        munge(sdp, codec: codec, audio: true)
    }

    /// Удаляет строки, начинающиеся с `a=extmap:{id}` (исправление совместимости
    /// с сервером: он не понимает extmap id 5).
    public static func stripExtmap(_ sdp: String, id: Int) -> String {
        let prefix = "a=extmap:\(id)"
        var out = ""
        for line in sdp.components(separatedBy: "\r\n") where !line.hasPrefix(prefix) {
            out += line
            out += "\r\n"
        }
        return out
    }

    /// Порт `lh/z.java:m(String str, String str2, boolean z10)`.
    private static func munge(_ sdp: String, codec: String, audio: Bool) -> String {
        // Java: str.split("\r\n") — хвостовые пустые строки отбрасываются.
        var lines = sdp.components(separatedBy: "\r\n")
        while lines.last == "" { lines.removeLast() }

        let mediaPrefix = audio ? "m=audio " : "m=video "

        guard let mediaIndex = lines.firstIndex(where: { $0.hasPrefix(mediaPrefix) }) else {
            // "No mediaDescription line, so can't prefer <codec>"
            return sdp
        }

        // Java: Pattern.compile("^a=rtpmap:(\\d+) " + codec + "(/\\d+)+[\r]?$")
        let payloadTypes = lines.compactMap { line -> String? in
            payloadType(of: line, codec: codec)
        }
        guard !payloadTypes.isEmpty else {
            // "No payload types with name <codec>"
            return sdp
        }

        let mediaLine = lines[mediaIndex]
        let parts = mediaLine.components(separatedBy: " ")
        guard parts.count > 3 else {
            // "Wrong SDP media description format: <m-line>"
            return sdp
        }

        // parts[0...2] = "m=video", порт, протокол; дальше — список payload-type'ов.
        let head = Array(parts[0..<3])
        var tail = Array(parts[3...])
        // Java: arrayList2.removeAll(preferred)
        tail.removeAll { payloadTypes.contains($0) }
        // Java: head + preferred + tail
        var reordered = head
        reordered.append(contentsOf: payloadTypes)
        reordered.append(contentsOf: tail)

        lines[mediaIndex] = reordered.joined(separator: " ")
        // Java: l(lines, "\r\n", true) — хвостовой разделитель сохраняется.
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Разбор строки `a=rtpmap:<pt> <codec>(/<clock>)+` с необязательным `\r` в конце.
    /// Эквивалент Java-регекса `^a=rtpmap:(\d+) CODEC(/\d+)+[\r]?$`.
    private static func payloadType(of line: String, codec: String) -> String? {
        var text = line
        if text.hasSuffix("\r") { text.removeLast() }

        guard text.hasPrefix("a=rtpmap:") else { return nil }
        let rest = String(text.dropFirst("a=rtpmap:".count))

        // <pt> <codec>(/<digits>)+
        guard let spaceIndex = rest.firstIndex(of: " ") else { return nil }
        let payloadType = String(rest[rest.startIndex..<spaceIndex])
        guard !payloadType.isEmpty, payloadType.allSatisfy({ $0.isNumber }) else { return nil }

        let name = String(rest[rest.index(after: spaceIndex)...])
        guard name.hasPrefix(codec) else { return nil }
        var remainder = String(name.dropFirst(codec.count))
        // Один или более повторов "/<цифры>"
        guard !remainder.isEmpty else { return nil }
        while !remainder.isEmpty {
            guard remainder.hasPrefix("/") else { return nil }
            remainder.removeFirst()
            let digits = remainder.prefix { $0.isNumber }
            guard !digits.isEmpty else { return nil }
            remainder.removeFirst(digits.count)
        }
        return payloadType
    }
}