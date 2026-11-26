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

/// Клиент REST API FogPlay.
///
/// Заголовок авторизации: `Authorization: Basic base64(token)`
/// (`ru/mts/remoteplay/authentification/api/Request_extKt.addAuthHeader`).
public struct APIClient {
    public let transport: APITransport
    /// Текущий токен сессии (после `mts-otp/`); `nil` — неавторизованный клиент.
    public var tokenProvider: () -> String?

    public init(transport: APITransport, tokenProvider: @escaping () -> String? = { nil }) {
        self.transport = transport
        self.tokenProvider = tokenProvider
    }

    // MARK: - Запрос

    /// Выполняет запрос и разбирает тело как JSON.
    @discardableResult
    public func perform(_ endpoint: APIEndpoint) async throws -> JSON {
        var headers = ["Accept": "application/json"]
        if endpoint.body != nil {
            headers["Content-Type"] = "application/json"
        }
        if let token = tokenProvider(), endpoint.requiresAuth {
            headers["Authorization"] = Self.authorizationHeader(token: token)
        }
        let request = APIRequest(method: endpoint.method, url: endpoint.url(),
                                 headers: headers, body: endpoint.body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await transport.data(for: request)
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.transport(String(describing: error))
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIError.httpStatus(http.statusCode, body: String(data: data, encoding: .utf8) ?? "")
        }

        do {
            return try JSONParser.parse(data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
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

    public func config(app: String) async throws -> JSON { try await perform(.config(app: app)) }

    public func games(search: String? = nil, genre: String? = nil, page: Int? = nil,
                      gamepad: Bool? = nil) async throws -> [FogplayGame] {
        FogplayGame.parseArray(try await perform(.games(search: search, genre: genre, page: page, gamepad: gamepad)))
    }

    public func game(id: Int) async throws -> JSON { try await perform(.game(id: id)) }

    public func library(page: Int? = nil) async throws -> [FogplayGame] {
        FogplayGame.parseArray(try await perform(.library(page: page)))
    }

    /// `GET api/content/computer/` — список компьютеров. `app` и `version`
    /// обязательны для сервера (см. `Endpoint.computers`).
    public func computers(app: String, version: String, gameId: Int? = nil) async throws -> JSON {
        try await perform(.computers(app: app, version: version, gameId: gameId))
    }

    public func computerAuto(app: String, version: String, gameId: Int) async throws -> JSON {
        try await perform(.computerAuto(app: app, version: version, gameId: gameId))
    }

    public func stunServers() async throws -> JSON { try await perform(.stunServers()) }

    // MARK: - Заказ / сессия

    public func createOrder(_ request: CreateOrderRequest) async throws -> CreateOrderBody {
        CreateOrderBody.parse(try await perform(.createOrder(request)))
    }

    public func orderStatus(id: Int) async throws -> OrderStatusResponse {
        OrderStatusResponse.parse(try await perform(.orderStatus(id: id)))
    }

    public func activeSessions() async throws -> JSON { try await perform(.activeSessions()) }

    public func finishSession() async throws -> SuccessResponse {
        SuccessResponse.parse(try await perform(.finishSession()))
    }
}