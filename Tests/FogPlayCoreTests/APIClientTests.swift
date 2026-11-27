import XCTest
@testable import FogPlayCore

// На Linux URLResponse/HTTPURLResponse живут в FoundationNetworking.
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class FakeTransport: APITransport {
    private(set) var requests: [APIRequest] = []
    var responseBody: String = "{}"
    var statusCode: Int = 200

    func data(for request: APIRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        let response = HTTPURLResponse(url: request.url, statusCode: statusCode,
                                       httpVersion: "HTTP/1.1", headerFields: nil)!
        return (Data(responseBody.utf8), response)
    }
}

final class APIClientTests: XCTestCase {

    private var transport: FakeTransport!
    private var client: APIClient!

    override func setUp() {
        super.setUp()
        transport = FakeTransport()
        client = APIClient(transport: transport, tokenProvider: { "secret-token" })
    }

    // MARK: - Идентификация клиента (app/version)

    /// Android шлёт `app`/`version`/`device_manufacturer` в каждый запрос к
    /// fogplay.mts.ru (`FogplayApiEnvironment`). Без них сервер отвечает 400
    /// «Отсутствуют обязательные параметры: app, version» — на этом падали
    /// и каталог, и выбор компьютера. identity навешивает их автоматически,
    /// поэтому забыть их в новом эндпоинте невозможно.
    func testIdentityAddsAppVersionToEveryRequest() async throws {
        client.identity = APIClientIdentity(app: "tvos:ru.mts.fogplay", version: "1.0")
        transport.responseBody = "[{\"id\":1,\"name\":\"Game\",\"gamepad\":\"1\"}]"
        _ = try await client.games()

        let query = queryString(transport.requests[0].url)
        XCTAssertEqual(query.prefix(3), [
            "app=tvos:ru.mts.fogplay", "version=1.0", "device_manufacturer=Apple"
        ])
    }

    func testIdentityCoversComputersAndOrderCreate() async throws {
        client.identity = APIClientIdentity(app: "tvos:ru.mts.fogplay", version: "1.0")
        transport.responseBody = "{\"computers\":[]}"
        _ = try await client.computers()
        transport.responseBody = "{\"orderId\":1,\"url\":\"s\"}"
        _ = try await client.createOrder(CreateOrderRequest(
            computerId: 1, tariffId: 1, app: "", version: "",
            deviceManufacturer: "Apple", deviceBrand: "Apple", deviceModel: "m",
            isTV: 1
        ))

        for request in transport.requests {
            let names = Set(queryString(request.url).map { $0.split(separator: "=", maxSplits: 1).first.map(String.init) ?? "" })
            XCTAssertTrue(names.contains("app"), "\(request.url) без app")
            XCTAssertTrue(names.contains("version"), "\(request.url) без version")
        }
    }

    /// Значения, заданные самим эндпоинтом, не перезаписываются identity.
    func testIdentityDoesNotOverrideEndpointValues() async throws {
        client.identity = APIClientIdentity(app: "tvos:ru.mts.fogplay", version: "1.0")
        transport.responseBody = "{\"computers\":[]}"
        _ = try await client.computers(app: "android:ru.mts.fogplay", version: "9.9.9")

        let query = queryString(transport.requests[0].url)
        XCTAssertTrue(query.contains("app=android:ru.mts.fogplay"))
        XCTAssertTrue(query.contains("version=9.9.9"))
        XCTAssertFalse(query.contains("app=tvos:ru.mts.fogplay"))
    }

    /// Авторизацию identity не трогает: Android шлёт туда только тело.
    func testIdentitySkipsLoginEndpoints() async throws {
        client.identity = APIClientIdentity(app: "tvos:ru.mts.fogplay", version: "1.0")
        transport.responseBody = "{\"form\":\"otp\",\"phone\":[\"79000000000\"]}"
        _ = try await client.submitPhone(PhoneSubmitRequest(
            phone: "79000000000", appId: "tvos:ru.mts.fogplay", deviceId: "d"
        ))

        XCTAssertEqual(transport.requests[0].url.absoluteString,
                       "https://fogplay.mts.ru/api/login/mts-phone/")
    }

    /// Механизм не ограничен каталогом и компьютерами: identity добавляет
    /// параметры и к «простым» эндпоинтам вроде stun-servers, у которых в
    /// коде своего query нет вовсе.
    func testIdentityCoversPlainContentEndpoints() async throws {
        client.identity = APIClientIdentity(app: "tvos:ru.mts.fogplay", version: "1.0")
        transport.responseBody = "[]"
        _ = try await client.stunServers()

        // absoluteString платформенно-зависим (':' на Linux, '%3A' на
        // macOS), поэтому сверяем путь и декодированный query.
        XCTAssertEqual(normalizedPath(transport.requests[0].url), "/api/content/stun-servers")
        XCTAssertEqual(queryString(transport.requests[0].url), [
            "app=tvos:ru.mts.fogplay", "version=1.0", "device_manufacturer=Apple"
        ])
    }

    func testGamesQueryIncludesPageSize() async throws {
        transport.responseBody = "[]"
        _ = try await client.games(page: 2, pageSize: 50)

        let query = queryString(transport.requests[0].url)
        XCTAssertTrue(query.contains("page=2"))
        XCTAssertTrue(query.contains("pageSize=50"))
    }

    /// Сервер пропускает только `android:ru.mts.fogplay`: `tvos:...` и
    /// пакет без префикса отвечают 403 Forbidden (проверено живыми
    /// запросами к /api/content/games/ — на этом порт падал на устройстве).
    /// Константа закреплена тестом, чтобы её не «починили» обратно.
    func testServerAcceptedAppIdentifier() {
        XCTAssertEqual(APIClientIdentity.serverAcceptedApp, "android:ru.mts.fogplay")
    }

    // MARK: - Хелперы (платформенные различия Foundation)

    /// Linux `URL.path` отбрасывает завершающий «/», Darwin — сохраняет.
    /// На «провод» влияет только абсолютный URL (его и проверяем отдельно),
    /// поэтому здесь сравниваем нормализованный путь.
    private func normalizedPath(_ url: URL) -> String {
        url.path.hasSuffix("/") ? String(url.path.dropLast()) : url.path
    }

    /// Linux `URLComponents.queryItems` может вернуть значение в
    /// percent-кодировке («Siri%20Remote»), Darwin — декодированным.
    private func queryString(_ url: URL) -> [String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return items.map { item in
            let value = (item.value ?? "")
                .replacingOccurrences(of: "+", with: " ")
                .removingPercentEncoding ?? (item.value ?? "")
            return "\(item.name)=\(value)"
        }
    }

    // MARK: - Авторизация

    func testSubmitPhoneRequest() async throws {
        transport.responseBody = "{\"form\":\"otp\",\"invalidCount\":0,\"phone\":[\"79000000000\"]}"
        let response = try await client.submitPhone(PhoneSubmitRequest(
            phone: "79000000000", appId: "tvos:ru.mts.fogplay", deviceId: "abc123"
        ))

        let request = transport.requests[0]
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.url.absoluteString, "https://fogplay.mts.ru/api/login/mts-phone/")
        XCTAssertEqual(request.headers["Accept"], "application/json")
        XCTAssertEqual(request.headers["Content-Type"], "application/json")
        XCTAssertNil(request.headers["Authorization"], "mts-phone/ не требует токена")

        let body = try JSONParser.parse(String(data: request.body!, encoding: .utf8)!)
        XCTAssertEqual(body["phone"]?.stringValue, "79000000000")
        XCTAssertEqual(body["appId"]?.stringValue, "tvos:ru.mts.fogplay")
        XCTAssertEqual(body["agreement"]?.boolValue, true)
        XCTAssertEqual(body["subscribe"]?.boolValue, true)

        XCTAssertEqual(response.form, "otp")
        XCTAssertEqual(response.phones, ["79000000000"])
    }

    func testOTPAddsNoAuthButReturnsToken() async throws {
        transport.responseBody = "{\"success\":true,\"token\":\"tok-123\"}"
        let response = try await client.submitOTP(OtpSubmitRequest(
            code: "1234", deviceId: "dev1", deviceName: "Apple-TV", appId: "tvos:ru.mts.fogplay"
        ))

        XCTAssertEqual(normalizedPath(transport.requests[0].url), "/api/login/mts-otp")
        let body = try JSONParser.parse(String(data: transport.requests[0].body!, encoding: .utf8)!)
        XCTAssertEqual(body["code"]?.stringValue, "1234")
        XCTAssertEqual(body["deviceName"]?.stringValue, "Apple-TV")
        XCTAssertTrue(response.success)
        XCTAssertEqual(response.token, "tok-123")
    }

    func testAuthorizationHeaderFormat() {
        XCTAssertEqual(APIClient.authorizationHeader(token: "tok"), "Basic " + Data("tok".utf8).base64EncodedString())
        XCTAssertEqual(APIClient.authorizationHeader(token: "tok"), "Basic dG9r")
    }

    func testLogoutRequiresAuth() async throws {
        transport.responseBody = "{\"success\":true}"
        let response = try await client.logout(LogoutRequest(deviceId: "dev1", appId: "tvos:x"))
        XCTAssertEqual(transport.requests[0].headers["Authorization"], "Basic c2VjcmV0LXRva2Vu")
        XCTAssertTrue(response.success)
    }

    // MARK: - Каталог и заказ

    func testGamesQueryParameters() async throws {
        transport.responseBody = "[{\"id\":1,\"name\":\"Game\",\"gamepad\":\"1\",\"images\":[\"a.png\"]}]"
        let games = try await client.games(search: "cyber", page: 2, gamepad: true)

        let url = transport.requests[0].url
        XCTAssertEqual(normalizedPath(url), "/api/content/games")
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let values = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(values["search"], "cyber")
        XCTAssertEqual(values["page"], "2")
        XCTAssertEqual(values["gamepad"], "1")

        XCTAssertEqual(games.count, 1)
        XCTAssertEqual(games[0].name, "Game")
        XCTAssertEqual(games[0].gamepad, "1")
        XCTAssertEqual(games[0].images, ["a.png"])
    }

    // Регрессия: `api/content/computer/` требует ОБЯЗАТЕЛЬНЫЕ @Query("app")
    // и @Query("version") (Android: ComputersRetrofitService.getComputers).
    // Без них сервер отвечает 400 «Отсутствуют обязательные параметры: app,
    // version» — на этом падал старт сессии на реальном Apple TV, потому что
    // порт звал computers() вообще без query.
    func testComputersSendsRequiredAppAndVersion() async throws {
        transport.responseBody = "{\"computers\":[{\"id\":7,\"tariff_id\":3,\"is_compatible_version\":true}]}"
        _ = try await client.computers(app: "tvos:ru.mts.fogplay", version: "1.0", gameId: 99)

        let request = transport.requests[0]
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.headers["Authorization"], "Basic c2VjcmV0LXRva2Vu")

        let query = queryString(request.url)
        XCTAssertEqual(query.prefix(3), [
            "app=tvos:ru.mts.fogplay", "version=1.0", "game_id=99"
        ])
        XCTAssertEqual(normalizedPath(request.url), "/api/content/computer")
        XCTAssertTrue(request.url.absoluteString.hasPrefix("https://fogplay.mts.ru/api/content/computer/?"))
    }

    func testComputersOmitsUnsetOptionalQuery() async throws {
        transport.responseBody = "{\"computers\":[]}"
        _ = try await client.computers(app: "tvos:ru.mts.fogplay", version: "1.0")

        let query = queryString(transport.requests[0].url)
        XCTAssertEqual(query, ["app=tvos:ru.mts.fogplay", "version=1.0"])
        XCTAssertFalse(query.contains { $0.hasPrefix("game_id=") })
        XCTAssertFalse(query.contains { $0.hasPrefix("turnIp=") })
    }

    func testComputerAutoSendsRequiredParameters() async throws {
        transport.responseBody = "{\"computers\":[]}"
        _ = try await client.computerAuto(app: "tvos:ru.mts.fogplay", version: "1.0", gameId: 5)

        let query = queryString(transport.requests[0].url)
        XCTAssertEqual(query.prefix(4), [
            "app=tvos:ru.mts.fogplay", "version=1.0", "game_id=5", "no_cache=1"
        ])
        XCTAssertEqual(normalizedPath(transport.requests[0].url), "/api/content/computer-auto")
    }

    // `AppConfigService.clientConfig`: @GET("config/") с обязательным
    // @Query("app") — та же ошибка 400, если его не передать.
    func testConfigSendsRequiredApp() async throws {
        transport.responseBody = "{}"
        _ = try await client.config(app: "tvos:ru.mts.fogplay")

        let query = queryString(transport.requests[0].url)
        XCTAssertEqual(query, ["app=tvos:ru.mts.fogplay"])
        XCTAssertEqual(normalizedPath(transport.requests[0].url), "/api/config")
    }

    func testCreateOrderQueryParameterOrder() async throws {
        transport.responseBody = "{\"orderId\":42,\"url\":\"sess-xyz\",\"status\":1}"
        let body = try await client.createOrder(CreateOrderRequest(
            computerId: 7, tariffId: 3, app: "tvos:ru.mts.fogplay", version: "1.0.0",
            deviceManufacturer: "Apple", deviceBrand: "Apple", deviceModel: "AppleTV14,1",
            deviceUID: "uid-1", isTV: 1, gameId: 99, gamepadType: "gamepad", gamepadModel: "Siri Remote"
        ))

        let request = transport.requests[0]
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.headers["Authorization"], "Basic c2VjcmV0LXRva2Vu")

        let query = queryString(request.url)
        XCTAssertEqual(query.prefix(8), [
            "computerId=7", "tariffId=3", "app=tvos:ru.mts.fogplay", "version=1.0.0",
            "device_manufacturer=Apple", "device_brand=Apple", "device_model=AppleTV14,1", "is_tv=1"
        ])
        XCTAssertTrue(query.contains("gameId=99"))
        // Имя параметра на проводе — `gamepad_type` (CheckoutRetrofitService:
        // @Query("gamepad_type") String str7), не `gamepadType`.
        XCTAssertTrue(query.contains("gamepad_type=gamepad"))
        XCTAssertTrue(query.contains("gamepadModel=Siri Remote"))
        XCTAssertFalse(query.contains { $0.hasPrefix("steamacc=") }, "незаданные query не отправляются")

        XCTAssertEqual(body.orderId, 42)
        XCTAssertEqual(body.url, "sess-xyz")
    }

    func testOrderStatusURL() async throws {
        transport.responseBody = "{\"status\":2,\"url\":\"sess-1\"}"
        let status = try await client.orderStatus(id: 42)
        XCTAssertEqual(transport.requests[0].url.absoluteString,
                       "https://fogplay.mts.ru/api/order/status/?id=42")
        XCTAssertEqual(status.status, 2)
        XCTAssertEqual(status.url, "sess-1")
    }

    func testHTTPErrorThrows() {
        transport.statusCode = 401
        transport.responseBody = "{\"error\":\"unauthorized\"}"
        let expectation = expectation(description: "throws")
        Task {
            do {
                _ = try await client.userInfo()
                XCTFail("expected error")
            } catch let error as APIError {
                if case .httpStatus(let code, let body) = error {
                    XCTAssertEqual(code, 401)
                    XCTAssertTrue(body.contains("unauthorized"))
                } else {
                    XCTFail("unexpected error \(error)")
                }
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5)
    }

    func testContentHostEndpoints() {
        XCTAssertEqual(APIEndpoint.gamesPopular().url().absoluteString,
                       "http://api-devices.fogplay.mts.ru/games_popular.json")
        XCTAssertEqual(APIEndpoint.channelsFree().url().absoluteString,
                       "http://api-devices.fogplay.mts.ru/channels_free.json")
        XCTAssertEqual(APIEndpoint.signalingWebSocketURL.absoluteString, "wss://remoteplay.mts.ru/ws/")
    }
}