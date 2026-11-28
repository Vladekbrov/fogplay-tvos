import Foundation

// На Linux URLResponse/HTTPURLResponse/URLSession живут в отдельном модуле
// FoundationNetworking; на Apple-платформах они часть Foundation.
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// HTTP-запрос к API FogPlay.
public struct APIRequest {
    public let method: HTTPMethod
    public let url: URL
    public let headers: [String: String]
    public let body: Data?

    public init(method: HTTPMethod, url: URL, headers: [String: String] = [:], body: Data? = nil) {
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
    }
}

/// Транспорт HTTP. Реализация на URLSession — в `FogPlayNet`,
/// в тестах — фейк, который пишет точные байты запроса.
public protocol APITransport: AnyObject {
    func data(for request: APIRequest) async throws -> (Data, URLResponse)
}

public enum APIError: Error, Equatable {
    case httpStatus(Int, body: String)
    case transport(String)
    case decoding(String)
}

/// Идентификация клиента для API.
///
/// Android передаёт `app` = `"android:" + packageName`, `version` =
/// `PackageInfo.versionName` и `device_manufacturer` = `Build.MANUFACTURER`
/// в **каждый** запрос к `fogplay.mts.ru`, кроме авторизации
/// (`FogplayApi.java`, `FogplayApiEnvironment`). Порту этого не хватало:
/// `GET /api/content/games/` и `/api/content/computer/` без `app`/`version`
/// отвечают 400 «Отсутствуют обязательные параметры: app, version».
public struct APIClientIdentity {
    public var app: String
    public var version: String
    public var deviceManufacturer: String

    public init(app: String, version: String, deviceManufacturer: String = "Apple") {
        self.app = app
        self.version = version
        self.deviceManufacturer = deviceManufacturer
    }

    /// Значение `app`, которое принимает сервер.
    ///
    /// Android шлёт `"android:" + packageName` = `"android:ru.mts.fogplay"`
    /// (`rf/b.java` → `FogplayApiEnvironment`). Сервер сверяет `app` по
    /// белому списку — проверено живыми запросами к `/api/content/games/`:
    /// `android:ru.mts.fogplay` → 200, `tvos:ru.mts.fogplay(.tvos)` → 403,
    /// `ru.mts.fogplay` без префикса → 403. На этом порт и падал на
    /// устройстве: 403 Forbidden с пустым `message`. `version` и
    /// `device_manufacturer` сервер не проверяет.
    public static let serverAcceptedApp = "android:ru.mts.fogplay"

    /// Query-параметры, которые навешиваются на запросы к fogplay.mts.ru.
    public var query: [(String, String)] {
        [("app", app), ("version", version), ("device_manufacturer", deviceManufacturer)]
    }
}

/// Клиент REST API FogPlay.
///
/// Заголовок авторизации: `Authorization: Basic base64(token)`
/// (`ru/mts/remoteplay/authentification/api/Request_extKt.addAuthHeader`).
public struct APIClient {
    public let transport: APITransport
    /// Текущий токен сессии (после `mts-otp/`); `nil` — неавторизованный клиент.
    public var tokenProvider: () -> String?
    /// Идентификация клиента. `nil` — параметры не добавляются (тесты).
    public var identity: APIClientIdentity?

    public init(transport: APITransport, tokenProvider: @escaping () -> String? = { nil },
                identity: APIClientIdentity? = nil) {
        self.transport = transport
        self.tokenProvider = tokenProvider
        self.identity = identity
    }

    /// Добавляет `app`/`version`/`device_manufacturer` к запросам fogplay.mts.ru,
    /// если эндпоинт их ещё не задал (значения эндпоинта имеют приоритет).
    ///
    /// Авторизация (`api/login/*`) намеренно исключена: Android шлёт туда
    /// только тело запроса, а лишние query не ожидаются.
    ///
    /// public намеренно: внутренний метод в Release-сборке инлайнится в
    /// `perform` и его символ исчезает из бинарника — а именно по этому
    /// символу `check_endpoint_code.py` доказывает, что механизм попада
    /// в IPA. Публичный символ выживает, как и у APIClientIdentity.
    public func applyIdentity(to endpoint: APIEndpoint) -> APIEndpoint {
        guard let identity, endpoint.host == .fogplay,
              !endpoint.path.hasPrefix("api/login/") else { return endpoint }
        var query = endpoint.query
        // Учитываем только параметры с не-nil значением: эндпоинт вроде
        // computers() всегда добавляет пары ("app", nil)/("version", nil),
        // и если считать такой ключ «заданным», identity молча не сработает
        // — именно из-за этого computers() уходил без app/version.
        let existing = Set(query.compactMap { $0.1 == nil ? nil : $0.0 })
        for (name, value) in identity.query where !existing.contains(name) {
            query.append((name, value))
        }
        return APIEndpoint(method: endpoint.method, host: endpoint.host, path: endpoint.path,
                           query: query, body: endpoint.body, requiresAuth: endpoint.requiresAuth)
    }

    // MARK: - Запрос

    /// Выполняет запрос и разбирает тело как JSON.
    ///
    /// Каждый запрос и ответ пишется в `AppLogger` (категория `http`):
    /// когда после `order/create` деньги списаны, но стрим не начался,
    /// журнал покажет точный статус и тело ответа сервера — без Xcode и
    /// кабеля, прямо из браузера (`LogHTTPServer`). Заголовок
    /// `Authorization` намеренно не логируется.
    @discardableResult
    public func perform(_ endpoint: APIEndpoint) async throws -> JSON {
        let endpoint = applyIdentity(to: endpoint)
        var headers = ["Accept": "application/json"]
        if endpoint.body != nil {
            headers["Content-Type"] = "application/json"
        }
        if let token = tokenProvider(), endpoint.requiresAuth {
            headers["Authorization"] = Self.authorizationHeader(token: token)
        }
        let request = APIRequest(method: endpoint.method, url: endpoint.url(),
                                 headers: headers, body: endpoint.body)

        AppLogger.shared.log("→ \(request.method.rawValue) \(request.url.absoluteString)",
                             level: .debug, category: LogCategory.http)
        if let body = request.body, let text = String(data: body, encoding: .utf8) {
            AppLogger.shared.log("   request body: \(Self.preview(text))",
                                 level: .debug, category: LogCategory.http)
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await transport.data(for: request)
        } catch let error as APIError {
            AppLogger.shared.error("✗ \(request.method.rawValue) \(request.url.path) transport: \(error)",
                                   category: LogCategory.http)
            throw error
        } catch {
            let wrapped = APIError.transport(String(describing: error))
            AppLogger.shared.error("✗ \(request.method.rawValue) \(request.url.path) transport: \(wrapped)",
                                   category: LogCategory.http)
            throw wrapped
        }

        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? ""
            AppLogger.shared.error("✗ \(request.method.rawValue) \(request.url.path) HTTP \(statusCode) body: \(Self.preview(body))",
                                   category: LogCategory.http)
            throw APIError.httpStatus(http.statusCode, body: body)
        }

        do {
            let json = try JSONParser.parse(data)
            if let text = String(data: data, encoding: .utf8) {
                AppLogger.shared.log("← \(request.method.rawValue) \(request.url.path) HTTP \(statusCode) body: \(Self.preview(text))",
                                     level: .debug, category: LogCategory.http)
            }
            return json
        } catch {
            AppLogger.shared.error("✗ \(request.method.rawValue) \(request.url.path) decode: \(error)",
                                   category: LogCategory.http)
            throw APIError.decoding(String(describing: error))
        }
    }

    /// Обрезает тело запроса/ответа для журнала: полные JSON бывают по
    /// сотням килобайт, а в кольцевой буфер нужна суть. `order/create`
    /// помещается целиком — именно его ответ и диагностируем.
    static func preview(_ text: String, limit: Int = 1200) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "… [обрезано \(text.count) символов]"
    }

    /// `"Basic " + base64(token)` — стандартный base64 с padding.
    public static func authorizationHeader(token: String) -> String {
        "Basic " + Data(token.utf8).base64EncodedString()
    }

    // MARK: - Авторизация

    public func submitPhone(_ request: PhoneSubmitRequest) async throws -> PhoneSubmitResponse {
        PhoneSubmitResponse.parse(try await perform(.submitPhone(request)))
    }

    public func submitOTP(_ request: OtpSubmitRequest) async throws -> OtpSubmitResponse {
        OtpSubmitResponse.parse(try await perform(.submitOTP(request)))
    }

    public func submitCaptcha(_ request: CaptchaSubmitRequest) async throws -> OtpSubmitResponse {
        // Ответ капчи имеет ту же форму, что и OTP (success/token/form).
        OtpSubmitResponse.parse(try await perform(.submitCaptcha(request)))
    }

    public func logout(_ request: LogoutRequest) async throws -> SuccessResponse {
        SuccessResponse.parse(try await perform(.logout(request)))
    }

    public func userInfo() async throws -> JSON { try await perform(.userInfo()) }

    public func deviceList() async throws -> JSON { try await perform(.deviceList()) }

    // MARK: - Каталог

    public func config(app: String? = nil) async throws -> JSON { try await perform(.config(app: app)) }

    public func games(search: String? = nil, genre: String? = nil, page: Int? = nil,
                      pageSize: Int? = nil, gamepad: Bool? = nil) async throws -> [FogplayGame] {
        FogplayGame.parseArray(try await perform(.games(search: search, genre: genre, page: page,
                                                       pageSize: pageSize, gamepad: gamepad)))
    }

    public func game(id: Int) async throws -> JSON { try await perform(.game(id: id)) }

    public func library(page: Int? = nil) async throws -> [FogplayGame] {
        FogplayGame.parseArray(try await perform(.library(page: page)))
    }

    /// `GET api/content/computer/` — список компьютеров. `app` и `version`
    /// обязательны для сервера (см. `Endpoint.computers`).
    public func computers(app: String? = nil, version: String? = nil, gameId: Int? = nil,
                          save: Int? = nil, steamacc: Int? = nil,
                          hasStoreAccount: Int? = nil) async throws -> JSON {
        try await perform(.computers(app: app, version: version, gameId: gameId,
                                     save: save, steamacc: steamacc,
                                     hasStoreAccount: hasStoreAccount))
    }

    public func computerAuto(app: String? = nil, version: String? = nil, gameId: Int,
                             steamacc: Int? = nil) async throws -> AutoCandidates {
        AutoCandidates.parse(try await perform(.computerAuto(app: app, version: version,
                                                             gameId: gameId, steamacc: steamacc)))
    }

    public func stunServers() async throws -> JSON { try await perform(.stunServers()) }

    // MARK: - Заказ / сессия

    public func createOrder(_ request: CreateOrderRequest) async throws -> CreateOrderBody {
        CreateOrderBody.parse(try await perform(.createOrder(request)))
    }

    public func orderStatus(id: Int) async throws -> OrderStatusResponse {
        OrderStatusResponse.parse(try await perform(.orderStatus(id: id)))
    }

    public func activeSessions() async throws -> [FogplaySession] {
        FogplaySession.parseArray(try await perform(.activeSessions()))
    }

    /// `POST /api/order/finish-session/?hash=` — завершить сессию и освободить
    /// занятый ею компьютер.
    public func finishSession(hash: String) async throws -> SuccessResponse {
        SuccessResponse.parse(try await perform(.finishSession(hash: hash)))
    }
}