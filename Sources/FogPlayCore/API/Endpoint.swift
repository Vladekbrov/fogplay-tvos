import Foundation

public enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
}

/// Хосты FogPlay (`PROTOCOL.md` §1).
public enum FogPlayHost: String {
    /// REST API и авторизация.
    case fogplay = "https://fogplay.mts.ru"
    /// Контент (JSON-каталоги).
    case apiDevices = "http://api-devices.fogplay.mts.ru"
    /// Сигналинг и логи.
    case remoteplay = "https://remoteplay.mts.ru"

    public var baseURL: URL {
        URL(string: rawValue)!
    }
}

/// Эндпоинт REST API.
public struct APIEndpoint {
    public let method: HTTPMethod
    public let host: FogPlayHost
    /// Путь относительно хоста, например `api/login/mts-phone/`.
    public let path: String
    /// Query-параметры; `nil`-значения пропускаются (Retrofit-поведение).
    public let query: [(String, String?)]
    public let body: Data?
    /// Нужен ли заголовок `Authorization: Basic <token>`.
    public let requiresAuth: Bool

    public init(method: HTTPMethod, host: FogPlayHost = .fogplay, path: String,
                query: [(String, String?)] = [], body: Data? = nil, requiresAuth: Bool = false) {
        self.method = method
        self.host = host
        self.path = path
        self.query = query
        self.body = body
        self.requiresAuth = requiresAuth
    }

    /// Полный URL с query-строкой.
    public func url() -> URL {
        var components = URLComponents(url: host.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query
                .filter { $0.1 != nil }
                .map { URLQueryItem(name: $0.0, value: $0.1) }
            if components.queryItems?.isEmpty == true { components.queryItems = nil }
        }
        return components.url ?? host.baseURL.appendingPathComponent(path)
    }
}

public extension APIEndpoint {
    // MARK: - Авторизация (`ru/mts/fogplay/api/ktx/auth/FogplayAuthService.java`)

    static func submitPhone(_ request: PhoneSubmitRequest) -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/login/mts-phone/", body: request.json().data())
    }

    static func submitOTP(_ request: OtpSubmitRequest) -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/login/mts-otp/", body: request.json().data())
    }

    static func submitCaptcha(_ request: CaptchaSubmitRequest) -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/login/mts-captcha/", body: request.json().data())
    }

    static func logout(_ request: LogoutRequest) -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/login/logout/", body: request.json().data(), requiresAuth: true)
    }

    static func userInfo() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/login/user-info/", requiresAuth: true)
    }

    static func deviceList() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/login/device-list/", requiresAuth: true)
    }

    // MARK: - Каталог

    static func config() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/config/", requiresAuth: true)
    }

    static func games(search: String? = nil, genre: String? = nil, page: Int? = nil,
                      gamepad: Bool? = nil) -> APIEndpoint {
        var query: [(String, String?)] = []
        if let search { query.append(("search", search)) }
        if let genre { query.append(("genre", genre)) }
        if let page { query.append(("page", String(page))) }
        if let gamepad { query.append(("gamepad", gamepad ? "1" : nil)) }
        return APIEndpoint(method: .get, path: "api/content/games/", query: query, requiresAuth: true)
    }

    static func game(id: Int) -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/game/", query: [("id", String(id))], requiresAuth: true)
    }

    static func library(page: Int? = nil) -> APIEndpoint {
        var query: [(String, String?)] = []
        if let page { query.append(("page", String(page))) }
        return APIEndpoint(method: .get, path: "api/content/library/", query: query, requiresAuth: true)
    }

    static func highDemand() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/high-demand/", requiresAuth: true)
    }

    static func computers() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/computer/", requiresAuth: true)
    }

    static func computerAuto() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/computer-auto/", requiresAuth: true)
    }

    static func promoCodes() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/promo-codes/", requiresAuth: true)
    }

    static func stunServers() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/content/stun-servers/", requiresAuth: true)
    }

    static func review() -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/order/review/", requiresAuth: true)
    }

    // MARK: - Заказ / сессия (`CheckoutRetrofitService.java`)

    static func createOrder(_ request: CreateOrderRequest) -> APIEndpoint {
        var query: [(String, String?)] = [
            ("computerId", String(request.computerId)),
            ("tariffId", String(request.tariffId)),
            ("app", request.app),
            ("version", request.version),
            ("device_manufacturer", request.deviceManufacturer),
            ("device_brand", request.deviceBrand),
            ("device_model", request.deviceModel),
            ("is_tv", String(request.isTV))
        ]
        if let deviceUID = request.deviceUID { query.append(("device_uid", deviceUID)) }
        if let gameId = request.gameId { query.append(("gameId", String(gameId))) }
        if let steamAcc = request.steamAcc { query.append(("steamacc", String(steamAcc))) }
        if let isYandexTV = request.isYandexTV { query.append(("is_yandex_tv", String(isYandexTV))) }
        if let gamepadType = request.gamepadType { query.append(("gamepad_type", gamepadType)) }
        if let sberDeviceID = request.sberDeviceID { query.append(("sber_device_id", sberDeviceID)) }
        if let auto = request.auto { query.append(("auto", String(auto))) }
        if let autoAttempt = request.autoAttempt { query.append(("auto_attempt", String(autoAttempt))) }
        if let gamepadModel = request.gamepadModel { query.append(("gamepadModel", gamepadModel)) }
        if let network = request.network { query.append(("network", network)) }
        if let cardOnly = request.cardOnly { query.append(("card_only", String(cardOnly))) }
        if let second = request.second { query.append(("second", String(second))) }
        return APIEndpoint(method: .post, path: "api/order/create/", query: query, requiresAuth: true)
    }

    static func orderStatus(id: Int) -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/order/status/", query: [("id", String(id))], requiresAuth: true)
    }

    static func activeSessions() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/order/get-active-sessions/", requiresAuth: true)
    }

    static func history() -> APIEndpoint {
        APIEndpoint(method: .get, path: "api/order/history/", requiresAuth: true)
    }

    static func finishSession() -> APIEndpoint {
        APIEndpoint(method: .post, path: "api/order/finish-session/", requiresAuth: true)
    }

    // MARK: - Контент (второй хост)

    static func channelsFree() -> APIEndpoint {
        APIEndpoint(method: .get, host: .apiDevices, path: "channels_free.json")
    }

    static func gamesPopular() -> APIEndpoint {
        APIEndpoint(method: .get, host: .apiDevices, path: "games_popular.json")
    }

    // MARK: - Сигналинг

    /// WebSocket URL сигналинга.
    static var signalingWebSocketURL: URL {
        URL(string: "wss://remoteplay.mts.ru/ws/")!
    }
}