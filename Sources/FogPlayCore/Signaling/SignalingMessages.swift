import Foundation

/// ICE-сервер из серверного сообщения `init`.
///
/// Android (`lh/d0.java:d()`): `urls` может быть строкой или массивом,
/// `username`/`credential` необязательны (пустая строка по умолчанию).
public struct IceServer: Equatable {
    public let urls: [String]
    public let username: String?
    public let credential: String?

    public init(urls: [String], username: String? = nil, credential: String? = nil) {
        self.urls = urls
        self.username = username
        self.credential = credential
    }

    /// Разбор одного объекта `{"urls": ...|"url": ..., "username"?, "credential"?}`.
    public static func parse(_ json: JSON) -> IceServer? {
        guard case .object(let pairs) = json else { return nil }

        func value(_ key: String) -> JSON? {
            for pair in pairs where pair.0 == key { return pair.1 }
            return nil
        }

        var urls: [String] = []
        if let raw = value("urls") {
            switch raw {
            case .string(let single): urls = [single]
            case .array(let items):
                urls = items.compactMap { item -> String? in
                    if case .string(let s) = item { return s }
                    return nil
                }
            default: break
            }
        }
        if urls.isEmpty, case .string(let single) = value("url") ?? .null {
            urls = [single]
        }
        guard !urls.isEmpty else { return nil }

        let username = value("username")?.stringValue
        let credential = value("credential")?.stringValue
        return IceServer(urls: urls, username: username, credential: credential)
    }
}

/// Политика ICE-транспорта для `init_webrtc`.
public enum IceTransportPolicy: String {
    /// Wire-значение `"all"` — все кандидаты (STUN + TURN).
    case all = "all"
    /// Wire-значение `"relay"` — только TURN (в `sh/u.java` на уровне
    /// состояния это `relay_only`, но в сообщении уходит `relay`).
    case relay = "relay"
}

// MARK: - Клиент → сервер

/// Сообщения, которые клиент отправляет на `/topic/{sessionId}/server`.
///
/// Порядок полей и обёртки зафиксированы по `lh/d0.java`, `sh/u.java`, `lh/v.java`.
public enum ClientSignalingMessage {
    /// `{"id":"init_webrtc","client_hash":..,"limit_fps":60,"control_only":..,
    ///    "iceTransportPolicy":..,"gamepad":..?,"isPS":..?}`
    case initWebRTC(
        clientHash: String,
        controlOnly: Bool,
        iceTransportPolicy: IceTransportPolicy,
        gamepad: Bool?,
        isPS: Bool?
    )
    /// `{"id":"enabled","client_hash":".."}`
    case enabled(clientHash: String)
    /// `{"id":"answer","data":"<base64 {\"type\":\"answer\",\"sdp\":..}>"}`
    case answer(sdp: String)
    /// `{"id":"ice_candidate","data":"<base64 {\"candidate\":\"..\"}>"}`
    /// (обратите внимание: без `sdpMLineIndex`, в отличие от серверных кандидатов)
    case iceCandidate(candidate: String)

    /// JSON-представление сообщения.
    public func json() -> JSON {
        switch self {
        case .initWebRTC(let clientHash, let controlOnly, let policy, let gamepad, let isPS):
            var pairs: [(String, JSON)] = [
                ("id", .string("init_webrtc")),
                ("client_hash", .string(clientHash)),
                ("limit_fps", .int(60)),
                ("control_only", .bool(controlOnly)),
                ("iceTransportPolicy", .string(policy.rawValue))
            ]
            if let gamepad { pairs.append(("gamepad", .bool(gamepad))) }
            if let isPS { pairs.append(("isPS", .bool(isPS))) }
            return .object(pairs)

        case .enabled(let clientHash):
            return .object([
                ("id", .string("enabled")),
                ("client_hash", .string(clientHash))
            ])

        case .answer(let sdp):
            let payload = JSON.object([
                ("type", .string("answer")),
                ("sdp", .string(sdp))
            ])
            return .object([
                ("id", .string("answer")),
                ("data", .string(base64(payload.serialize())))
            ])

        case .iceCandidate(let candidate):
            let payload = JSON.object([("candidate", .string(candidate))])
            return .object([
                ("id", .string("ice_candidate")),
                ("data", .string(base64(payload.serialize())))
            ])
        }
    }

    /// Строка для тела SEND-кадра.
    public func wireString() -> String {
        json().serialize()
    }

    /// Стандартный base64 с padding — соответствует `android.util.Base64`
    /// с флагом `NO_WRAP` (= 2), который использует Android-клиент.
    private func base64(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }
}

// MARK: - Сервер → клиент

/// Сообщения с `/topic/{clientHash}/client`.
public enum ServerSignalingMessage {
    /// `{"id":"init","data":"<json-строка с массивом ICE-серверов>"}`
    case init_(iceServers: [IceServer])
    /// `{"id":"offer","data":"<base64 {\"type\":\"offer\",\"sdp\":..}>"}`
    case offer(type: String, sdp: String)
    /// `{"id":"candidate","data":"<base64 {\"sdpMLineIndex\":n,\"candidate\":..}>"}`
    case candidate(sdpMLineIndex: Int, candidate: String)
    /// `{"id":"connection_info","data":"{\"status\":\"invalid_connections_existed\"}"}`
    case connectionInfo(status: String)
    /// Неизвестный тип — клиент MTS логирует и игнорирует.
    case unknown(id: String)
    /// Сообщение распознано, но действий не требует: пустой `data` у
    /// `offer`/`candidate` (конец кандидатов) и т.п. Android-клиент
    /// (`lh/c0.java`) такие сообщения молча игнорирует
    /// (`if (!data.isEmpty())`) — порт тоже не должен падать.
    case ignored(id: String, reason: String)

    /// Разбор серверного сообщения. Бросает `SignalingError`, если JSON битый.
    public static func parse(_ text: String) throws -> ServerSignalingMessage {
        let root: JSON
        do {
            root = try JSONParser.parse(text)
        } catch {
            throw SignalingError.malformedJSON(String(describing: error))
        }
        return try parse(root)
    }

    public static func parse(_ root: JSON) throws -> ServerSignalingMessage {
        guard case .object = root else { throw SignalingError.malformedJSON("root is not an object") }
        guard let id = root["id"]?.stringValue else {
            throw SignalingError.missingField("id")
        }

        switch id {
        case "init":
            guard let data = root["data"]?.stringValue, !data.isEmpty else {
                // Android при пустом data показывает ошибку, но сессию не
                // рвёт; обработать пустой init нечем — игнорируем.
                return .ignored(id: "init", reason: "empty data")
            }
            return .init_(iceServers: try parseIceServers(data))

        case "offer":
            guard let data = root["data"]?.stringValue, !data.isEmpty else {
                // Android (`lh/c0.java`): `if (!string2.isEmpty())` —
                // пустой offer молча игнорируется.
                return .ignored(id: "offer", reason: "empty data")
            }
            let decoded = try decodeBase64JSON(data)
            guard let type = decoded["type"]?.stringValue,
                  let sdp = decoded["sdp"]?.stringValue else {
                throw SignalingError.missingField("type/sdp")
            }
            return .offer(type: type, sdp: sdp)

        case "candidate":
            guard let data = root["data"]?.stringValue, !data.isEmpty else {
                // Пустой candidate = конец кандидатов (end-of-candidates).
                // Android такие сообщения тоже молча пропускает.
                return .ignored(id: "candidate", reason: "empty data (end of candidates)")
            }
            let decoded = try decodeBase64JSON(data)
            guard let candidate = decoded["candidate"]?.stringValue else {
                throw SignalingError.missingField("candidate")
            }
            let lineIndex = decoded["sdpMLineIndex"]?.intValue ?? 0
            return .candidate(sdpMLineIndex: lineIndex, candidate: candidate)

        case "connection_info":
            // data — JSON-строка: {"status":"invalid_connections_existed"}
            let status: String
            if let data = root["data"]?.stringValue,
               let parsed = try? JSONParser.parse(data) {
                status = parsed["status"]?.stringValue ?? ""
            } else {
                status = root["data"]?["status"]?.stringValue ?? ""
            }
            return .connectionInfo(status: status)

        default:
            return .unknown(id: id)
        }
    }

    /// Разбор двойной обёртки ICE-серверов из `init`.
    ///
    /// Android (`lh/c0.java`, case 2):
    /// ```java
    /// new JSONArray(new JSONArray(jSONObject.getString("data")).getString(0))
    /// ```
    /// то есть `data` — JSON-массив, чей элемент [0] — **строка**, внутри
    /// которой лежит JSON-массив ICE-серверов. Либерально принимаем и вариант,
    /// где `data` сразу массив объектов.
    private static func parseIceServers(_ data: String) throws -> [IceServer] {
        let outer: JSON
        do {
            outer = try JSONParser.parse(data)
        } catch {
            throw SignalingError.malformedJSON("init data: \(error)")
        }

        var items: [JSON] = []

        if case .array(let outerItems) = outer, !outerItems.isEmpty {
            let first = outerItems[0]
            if case .string(let inner) = first {
                // Двойная обёртка: element[0] — строка с массивом ICE.
                guard case .array(let innerItems) = try? JSONParser.parse(inner) else {
                    throw SignalingError.malformedJSON("init inner data")
                }
                items = innerItems
            } else {
                items = outerItems
            }
        } else if case .array(let outerItems) = outer {
            items = outerItems
        } else {
            throw SignalingError.malformedJSON("init data is not an array")
        }

        let servers = items.compactMap { IceServer.parse($0) }
        if servers.isEmpty {
            throw SignalingError.malformedJSON("init data has no ice servers")
        }
        return servers
    }

    private static func decodeBase64JSON(_ data: String) throws -> JSON {
        guard let bytes = Data(base64Encoded: data),
              let text = String(data: bytes, encoding: .ascii) else {
            throw SignalingError.malformedBase64
        }
        do {
            return try JSONParser.parse(text)
        } catch {
            throw SignalingError.malformedJSON(String(describing: error))
        }
    }
}

public enum SignalingError: Error, Equatable {
    case malformedJSON(String)
    case malformedBase64
    case missingField(String)
}