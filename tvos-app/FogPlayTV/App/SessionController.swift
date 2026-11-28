import Foundation
import Combine
import SwiftUI
import FogPlayCore
import FogPlayNet

/// Приёмник состояния геймпада (реализуется контроллером сессии).
public protocol GamepadSender: AnyObject {
    func sendGamepadState(_ state: GamepadState)
}

/// Приёмник «сырых» сообщений data channel (статистика стрима и т.п.).
public protocol DataChannelSink: AnyObject {
    var onDataMessage: ((String) -> Void)? { get set }
}

/// Поверхность рендера видео (реализуется реальным WebRTC-адаптером).
public protocol VideoRenderTarget: AnyObject {
    func attachVideoView(_ view: UIView)
}

/// Мозг приложения: авторизация, каталог, заказ сессии, стрим, ввод.
///
/// Вся навигация по протоколу описана в `fogplay_re/PROTOCOL.md`; здесь —
/// только склейка UI с `FogPlayCore`/`FogPlayNet`. Класс намеренно не
/// актор-изолирован: обновления `@Published` выполняются в `Task { @MainActor in }`,
/// а колбэки транспорта приходят на главную очередь.
public final class SessionController: ObservableObject {

    public enum Phase: Equatable {
        case login
        case otp(phone: String)
        case catalog
        case connecting
        case streaming
    }

    public struct StreamStats: Equatable {
        public var fps: Int = 0
        public var preset: String = ""
        public var resolution: String = ""
        public var encodeFull: Double = 0
        public var gpuUsage: Double = 0

        public init() {}
    }

    // MARK: - Состояние для UI

    @Published public private(set) var phase: Phase = .login
    @Published public private(set) var games: [FogplayGame] = []
    @Published public private(set) var statusText: String = ""
    @Published public private(set) var errorText: String?
    @Published public private(set) var stats: StreamStats = StreamStats()
    @Published public private(set) var isGamepadConnected: Bool = false
    @Published public private(set) var selectedGame: FogplayGame?
    @Published public private(set) var isBusy: Bool = false
    @Published public private(set) var sessionState: RemotePlaySession.State = .idle
    /// URL журнала для браузера (`http://<IP>:<port><path>`); `nil`, если
    /// лог-сервер не поднялся. Показывается в UI, чтобы пользователь мог
    /// открыть журнал и диагностировать сбой без Xcode и кабеля.
    @Published public private(set) var logURL: String?
    /// Результат самопроверки лог-сервера (запрос на 127.0.0.1 тем же
    /// путём, что и браузер): отличает «сервер мёртв» от «сеть не пускает».
    @Published public private(set) var logServerStatus: String = "не проверялся"
    /// Статус выгрузки журнала в интернет (ссылка, которую открывает агент).
    @Published public private(set) var journalUploadStatus: String = ""

    // MARK: - Зависимости

    public let auth: AuthStore
    public let api: APIClient
    public let input: GameControllerInput

    private var session: RemotePlaySession?
    private var rtcClient: RTCClient?
    private let rtcFactory: () -> RTCClient
    private let log: (String) -> Void

    // MARK: - Init

    public init(
        auth: AuthStore = AuthStore(),
        transport: APITransport = URLSessionTransport(),
        rtcFactory: @escaping () -> RTCClient = { StubRTCClient() },
        log: @escaping (String) -> Void = { AppLogger.shared.log($0, level: .debug, category: LogCategory.signaling) }
    ) {
        self.auth = auth
        // Идентификация клиента: Android шлёт app/version/device_manufacturer
        // в каждый запрос к fogplay.mts.ru (FogplayApiEnvironment). Без них
        // сервер отвечает 400 «Отсутствуют обязательные параметры: app, version»
        // на каталоге и на выборе компьютера.
        self.api = APIClient(
            transport: transport,
            tokenProvider: { [auth] in auth.token },
            identity: APIClientIdentity(
                app: auth.appId,
                version: Self.clientVersion,
                deviceManufacturer: "Apple"
            )
        )
        self.rtcFactory = rtcFactory
        self.log = log
        self.input = GameControllerInput()

        // Поднимаем локальный журнал (открывается в браузере по logURL) до
        // любых сетевых вызовов, чтобы залогировать и каталог, и order/create.
        LogHTTPServer.shared.onStateChange = { [weak self] running in
            // Слушатель подтвердил готовность (или упал) уже после init —
            // адрес на экране должен отражать реальное состояние.
            DispatchQueue.main.async {
                self?.logURL = LogHTTPServer.shared.publicURL
                if !running {
                    self?.logServerStatus = "лог-сервер упал после запуска"
                }
            }
        }
        LogHTTPServer.shared.start()
        self.logURL = LogHTTPServer.shared.publicURL
        AppLogger.shared.info(
            "app: запуск, журнал по адресу \(logURL ?? "недоступен")"
            + " (Wi-Fi IP: \(LogHTTPServer.localWiFiIPAddress() ?? "не определён"))",
            category: LogCategory.app
        )
        if logURL == nil {
            AppLogger.shared.error(
                "лог-сервер не показал URL: порт \(LogHTTPServer.shared.port),"
                + " isRunning=\(LogHTTPServer.shared.isRunning)",
                category: LogCategory.app
            )
        }
        AppLogger.shared.info(
            "app: версия \(appVersion) (сборка \(appBuild))",
            category: LogCategory.app
        )
        // Авто-самопроверка: статус лог-сервера в подвале должен быть живым
        // сразу при запуске, иначе «не проверялся» выглядит как поломка.
        // Первый прогон — через секунду (слушателю нужно стать .ready),
        // дальше — раз в 15 с.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.testLogServer()
        }
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) {
            [weak self] _ in
            self?.testLogServer()
        }

        input.sender = self
        if auth.isAuthorized {
            self.phase = .catalog
            self.loadGames()
        }
    }

    /// Версия сборки из бандла (`MARKETING_VERSION`) — показывается в UI
    /// и пишется в журнал, чтобы по логу сразу понять, какая сборка
    /// на приставке.
    public var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    public var appBuild: String {
        Bundle.main.infoDictionary?["CFBundleCurrentProjectVersion"] as? String ?? "?"
    }

    // MARK: - Диагностика лог-сервера

    /// Проверяет лог-сервер изнутри приложения: запрос на 127.0.0.1 тем же
    /// путём, что и браузер. Ответ есть — сервер жив, проблема в сети;
    /// нет ответа — проблема в самом слушателе.
    public func testLogServer() {
        logServerStatus = "проверяю…"
        LogHTTPServer.shared.selftest { [weak self] ok, detail in
            let status = (ok ? "✓ локалка ок: " : "✗ сервер не отвечает: ") + detail
            AppLogger.shared.info("самопроверка лог-сервера: \(status)", category: LogCategory.app)
            DispatchQueue.main.async {
                self?.logServerStatus = status
            }
        }
    }

    /// Выгружает очищенный журнал в интернет и показывает ссылку: приставка
    /// и ПК могут быть в разных сетях, а ссылку откроет агент на ПК.
    public func uploadJournal() {
        journalUploadStatus = "выгружаю журнал…"
        LogUploader.upload(journal: AppLogger.shared.exportText()) { [weak self] result in
            let status: String
            switch result {
            case .success(let url):
                status = "ссылка: \(url)"
            case .failure(let error):
                status = "не вышло: \(error.localizedDescription)"
            }
            AppLogger.shared.info("выгрузка журнала: \(status)", category: LogCategory.app)
            DispatchQueue.main.async {
                self?.journalUploadStatus = status
            }
        }
    }

    // MARK: - Авторизация

    public func submitPhone(_ phone: String) {
        let digits = String(phone.filter { $0.isNumber }.suffix(11))
        guard digits.count == 11, digits.hasPrefix("7") else {
            errorText = "Введите номер в формате 79XXXXXXXXX"
            return
        }
        isBusy = true
        errorText = nil
        Task { @MainActor in
            do {
                let response = try await api.submitPhone(
                    PhoneSubmitRequest(phone: digits, appId: auth.appId, deviceId: auth.deviceId)
                )
                isBusy = false
                switch response.form {
                case "otp":
                    phase = .otp(phone: digits)
                    statusText = "Код отправлен по SMS"
                case "captcha":
                    errorText = "Сервер запросил капчу — в порте она не поддерживается"
                default:
                    errorText = "Сервер не принял номер (invalidCount=\(response.invalidCount ?? 0))"
                }
            } catch {
                isBusy = false
                errorText = describe(error)
            }
        }
    }

    public func submitOTP(_ code: String) {
        let digits = String(code.filter { $0.isNumber })
        guard digits.count >= 4 else {
            errorText = "Код должен быть не короче 4 цифр"
            return
        }
        isBusy = true
        errorText = nil
        Task { @MainActor in
            do {
                let response = try await api.submitOTP(
                    OtpSubmitRequest(code: digits, deviceId: auth.deviceId,
                                     deviceName: auth.deviceName, appId: auth.appId)
                )
                isBusy = false
                if response.success, let token = response.token, !token.isEmpty {
                    auth.token = token
                    statusText = "Авторизация выполнена"
                    phase = .catalog
                    loadGames()
                } else if response.form == "otp" {
                    errorText = "Неверный код, попробуйте снова"
                } else {
                    errorText = "Сервер не выдал токен"
                }
            } catch {
                isBusy = false
                errorText = describe(error)
            }
        }
    }

    /// Возврат с экрана OTP к вводу номера.
    public func backToPhone() {
        errorText = nil
        statusText = ""
        phase = .login
    }

    public func logout() {
        stopStream()
        auth.clear()
        games = []
        selectedGame = nil
        statusText = ""
        errorText = nil
        phase = .login
    }

    // MARK: - Каталог

    public func loadGames() {
        isBusy = true
        Task { @MainActor in
            do {
                let games = try await api.games(page: 1, gamepad: true)
                self.games = games
                isBusy = false
                statusText = games.isEmpty ? "Каталог пуст" : "Игр: \(games.count)"
            } catch {
                isBusy = false
                errorText = describe(error)
            }
        }
    }

    // MARK: - Сессия

    public func startStream(_ game: FogplayGame) {
        AppLogger.shared.info("startStream: \"\(game.name)\" (id=\(game.id))", category: LogCategory.ui)
        selectedGame = game
        phase = .connecting
        errorText = nil
        statusText = "Ищем доступный компьютер…"
        isBusy = true

        Task { @MainActor in
            do {
                // `app`/`version` добавляет identity в APIClient (Android шлёт их в каждый
                // запрос к fogplay.mts.ru). Без них сервер отвечает 400
                // «Отсутствуют обязательные параметры: app, version».
                let computers = try await api.computers(gameId: game.id)
                guard let target = Self.pickComputer(computers) else {
                    throw SessionError.failed("нет совместимых компьютеров")
                }
                statusText = "Создаём сессию…"

                AppLogger.shared.info(
                    "выбран компьютер: id=\(target.computerId) name=\(target.name ?? "?") needSteamAccount=\(target.needSteamAccount)",
                    category: LogCategory.session
                )

                // Если активная сессия уже есть — подключаемся к ней вместо
                // нового заказа: каждый order/create создаёт заказ и списывает
                // деньги, а сессию можно переиспользовать.
                if let active = try? await api.activeSessions() {
                    AppLogger.shared.info(
                        "get-active-sessions: \(Self.previewJSON(active))",
                        category: LogCategory.session
                    )
                    if let existing = Self.extractSessionId(active) {
                        AppLogger.shared.info(
                            "найдена активная сессия \(existing) — подключаюсь к ней",
                            category: LogCategory.session
                        )
                        isBusy = false
                        connectSignaling(sessionId: existing)
                        return
                    }
                }

                let order = try await api.createOrder(CreateOrderRequest(
                    computerId: target.computerId,
                    tariffId: target.tariffId,
                    app: auth.appId,
                    version: Self.clientVersion,
                    deviceManufacturer: "Apple",
                    deviceBrand: "Apple",
                    deviceModel: auth.deviceName,
                    deviceUID: auth.deviceId,
                    isTV: 1,
                    gameId: game.id,
                    gamepadType: "gamepad",
                    gamepadModel: "Siri Remote",
                    network: "wifi"
                ))

                AppLogger.shared.info("order/create OK: orderId=\(order.orderId.map { String($0) } ?? "nil") url=\(order.url ?? "nil") status=\(order.status.map { String($0) } ?? "nil") hasBooked=\(order.hasBooked.map { String($0) } ?? "nil") alreadyBooked=\(order.thisComputerAlreadyBooked.map { String($0) } ?? "nil") error=\(order.error ?? "nil") errorCode=\(order.errorCode ?? "nil") payError=\(order.payError ?? "nil") paymentURL=\(order.paymentURL ?? "nil")", category: LogCategory.session)

                if let sessionId = order.url, !sessionId.isEmpty {
                    isBusy = false
                    connectSignaling(sessionId: sessionId)
                    return
                }

                // Заказ создан, но session id не пришёл. Опрашиваем статус
                // заказа: сессия может выделяться асинхронно, её идентификатор
                // приходит в url/hash ответа order/status.
                AppLogger.shared.info(
                    "order/create без url (orderId=\(order.orderId.map { String($0) } ?? "nil"), status=\(order.status.map { String($0) } ?? "nil")) — опрашиваю order/status",
                    category: LogCategory.session
                )
                var resolvedSessionId: String?
                if let orderId = order.orderId {
                    for attempt in 1...20 {
                        try await Task.sleep(for: .seconds(2))
                        guard let st = try? await api.orderStatus(id: orderId) else { continue }
                        AppLogger.shared.info(
                            "order/status #\(attempt): id=\(st.id.map { String($0) } ?? "nil") status=\(st.status.map { String($0) } ?? "nil") hash=\(st.hash ?? "nil") remainSeconds=\(st.remainSeconds.map { String($0) } ?? "nil") foundCancel=\(st.foundCancel.map { String($0) } ?? "nil") url=\(st.url ?? "nil")",
                            category: LogCategory.session
                        )
                        if let foundCancel = st.foundCancel, foundCancel { break }
                        if let url = st.url, !url.isEmpty {
                            resolvedSessionId = url
                            break
                        }
                        if let hash = st.hash, !hash.isEmpty {
                            AppLogger.shared.info(
                                "order/status: url нет — пробую hash как sessionId",
                                category: LogCategory.session
                            )
                            resolvedSessionId = hash
                            break
                        }
                    }
                }

                if let sessionId = resolvedSessionId {
                    isBusy = false
                    connectSignaling(sessionId: sessionId)
                    return
                }

                throw SessionError.failed(Self.noSessionReason(order: order, computer: target))
            } catch {
                isBusy = false
                AppLogger.shared.error("startStream failed → back to menu: \(describe(error))", category: LogCategory.session)
                errorText = describe(error)
                phase = .catalog
            }
        }
    }

    public func stopStream() {
        session?.disconnect()
        session = nil
        rtcClient?.close()
        rtcClient = nil
        input.stop()
        isGamepadConnected = false
        if phase == .streaming || phase == .connecting {
            phase = .catalog
        }
    }

    private func connectSignaling(sessionId: String) {
        AppLogger.shared.info("connectSignaling: sessionId=\(sessionId)", category: LogCategory.session)
        let client = rtcFactory()
        rtcClient = client
        (client as? DataChannelSink)?.onDataMessage = { [weak self] text in
            Task { @MainActor in
                self?.handleDataMessage(text)
            }
        }

        let options = RemotePlaySession.Options(
            sessionId: sessionId,
            controlOnly: false,
            relayOnly: false,
            gamepad: true,
            isPS: false,
            // Android предпочитает H265; если offer сервера его не содержит,
            // мангнг не сломает SDP — PT просто не переместится.
            preferredVideoCodec: "H265"
        )

        let stomp = StompWebSocketClient(url: APIEndpoint.signalingWebSocketURL, log: log)
        let session = RemotePlaySession(options: options, stomp: stomp, rtc: client)
        session.delegate = self
        self.session = session
        session.start()

        input.start()
        statusText = "Подключаемся к сигналингу…"
    }

    // MARK: - Ввод

    public func attachVideoView(_ view: UIView) {
        (rtcClient as? VideoRenderTarget)?.attachVideoView(view)
    }

    public func sendText(_ text: String) {
        for character in text {
            session?.send(.unicodeInput(String(character)))
        }
    }

    public func sendCharacter(_ character: Character) {
        if let press = KeyPress.from(character: character) {
            session?.send(press.keydown)
            session?.send(press.keyup)
        } else {
            session?.send(.unicodeInput(String(character)))
        }
    }

    private func handleDataMessage(_ text: String) {
        guard let message = DataChannelMessage.parse(text) else { return }
        if case .stats(let fps, let preset, let resolutions, let encodeFull, let gpu) = message {
            var updated = StreamStats()
            updated.fps = fps
            updated.preset = preset
            if let first = resolutions.first {
                updated.resolution = "\(first.0)×\(first.1)"
            }
            updated.encodeFull = encodeFull ?? 0
            updated.gpuUsage = gpu ?? 0
            stats = updated
        }
    }

    // MARK: - Утилиты

    public static var clientVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    /// Выбор компьютера из `GET /api/content/computer/`
    /// (`ComputersResponse`: `{computers: [{id, tariff_id, is_compatible_version, ...}]}`).
    public struct ComputerChoice {
        public let computerId: Int
        public let tariffId: Int
        public let name: String?
        /// Компьютер требует привязанного Steam-аккаунта пользователя
        /// (`need_steam_account`). Без привязанного аккаунта сервер создаёт
        /// заказ, но не выдаёт сессию — поэтому такие компьютеры выбираем
        /// только если других нет.
        public let needSteamAccount: Bool

        public init(computerId: Int, tariffId: Int, name: String?, needSteamAccount: Bool) {
            self.computerId = computerId
            self.tariffId = tariffId
            self.name = name
            self.needSteamAccount = needSteamAccount
        }
    }

    public static func pickComputer(_ json: JSON) -> ComputerChoice? {
        var candidates: [JSON] = []
        if case .array(let items) = json {
            candidates = items
        } else if let computers = json["computers"], case .array(let items) = computers {
            candidates = items
        } else if let data = json["data"], case .array(let items) = data {
            candidates = items
        } else if let data = json["data"], let computers = data["computers"],
                  case .array(let items) = computers {
            candidates = items
        }

        var steamFallback: ComputerChoice?
        for candidate in candidates {
            let id = candidate["id"]?.stringValue ?? candidate["id"]?.intValue.map(String.init)
            let tariff = candidate["tariff_id"]?.stringValue ?? candidate["tariff_id"]?.intValue.map(String.init)
            guard let id = id, let tariff = tariff,
                  let computerId = Int(id), let tariffId = Int(tariff) else { continue }
            if let compatible = candidate["is_compatible_version"]?.boolValue, !compatible { continue }
            let needSteam = candidate["need_steam_account"]?.boolValue ?? false
            let choice = ComputerChoice(
                computerId: computerId, tariffId: tariffId,
                name: candidate["name"]?.stringValue, needSteamAccount: needSteam
            )
            // Сначала компьютеры без требования Steam — на них сессия
            // выделяется без привязанного аккаунта.
            if !needSteam { return choice }
            if steamFallback == nil { steamFallback = choice }
        }
        return steamFallback
    }


    /// Причина, по которой сессия не выделена — максимально конкретно,
    /// чтобы по журналу и экрану было понятно, что мешает.
    private static func noSessionReason(order: CreateOrderBody, computer: ComputerChoice) -> String {
        var parts: [String] = []
        if let orderId = order.orderId { parts.append("заказ \(orderId) создан") }
        if let status = order.status { parts.append("статус заказа \(status)") }
        if computer.needSteamAccount {
            parts.append("компьютер «\(computer.name ?? "?")» требует привязанного Steam-аккаунта")
        }
        if let payError = order.payError, !payError.isEmpty { parts.append("payError=\(payError)") }
        if let payDescription = order.payErrorDescription, !payDescription.isEmpty {
            parts.append(payDescription)
        }
        if let error = order.error, !error.isEmpty { parts.append("error=\(error)") }
        parts.append("сервер не выдал session id")
        return parts.joined(separator: "; ")
    }

    /// Session id из ответа get-active-sessions (формат не документирован —
    /// ищем очевидные поля).
    static func extractSessionId(_ json: JSON) -> String? {
        let keys = ["url", "session", "sessionId", "session_id", "hash"]
        func value(_ object: JSON) -> String? {
            for key in keys {
                if let string = object[key]?.stringValue, !string.isEmpty { return string }
            }
            return nil
        }
        if let direct = value(json) { return direct }
        if case .array(let items) = json, let first = items.first, let found = value(first) {
            return found
        }
        if let data = json["data"] {
            if let direct = value(data) { return direct }
            if case .array(let items) = data, let first = items.first, let found = value(first) {
                return found
            }
        }
        return nil
    }

    /// Усечённый текст JSON для журнала.
    static func previewJSON(_ json: JSON, limit: Int = 1500) -> String {
        let text = json.serialize()
        return text.count > limit
            ? String(text.prefix(limit)) + "… [обрезано \(text.count) символов]"
            : text
    }

    private func describe(_ error: Error) -> String {
        if let apiError = error as? APIError {
            switch apiError {
            case .httpStatus(let code, let body):
                return "Ошибка \(code): \(String(body.prefix(200)))"
            case .transport(let message):
                return "Сеть: \(message)"
            case .decoding(let message):
                return "Разбор ответа: \(message)"
            }
        }
        if let sessionError = error as? SessionError, case .failed(let reason) = sessionError {
            return reason
        }
        return error.localizedDescription
    }
}

// MARK: - RemotePlaySessionDelegate

extension SessionController: RemotePlaySessionDelegate {

    public func remotePlaySession(_ session: RemotePlaySession, didChangeState state: RemotePlaySession.State) {
        sessionState = state
        statusText = Self.describe(state: state)
        switch state {
        case .streaming:
            phase = .streaming
        case .failed(let reason):
            errorText = reason
            if phase == .streaming { phase = .connecting }
        case .finished:
            input.stop()
            isGamepadConnected = false
            if phase == .streaming { phase = .catalog }
        default:
            break
        }
    }

    public func remotePlaySessionDidStartStreaming(_ session: RemotePlaySession) {
        phase = .streaming
        statusText = "Стрим идёт"
    }

    public func remotePlaySession(_ session: RemotePlaySession, didFailWithError error: Error) {
        errorText = describe(error)
    }

    public func remotePlaySession(_ session: RemotePlaySession, didReceiveInfo info: String) {
        statusText = info
    }

    public static func describe(state: RemotePlaySession.State) -> String {
        switch state {
        case .idle: return "Ожидание"
        case .connecting: return "Подключение к сигналингу…"
        case .connected: return "Сигналинг подключён"
        case .negotiating: return "Согласование WebRTC…"
        case .streaming: return "Стрим идёт"
        case .disconnecting: return "Отключаемся…"
        case .finished: return "Сессия завершена"
        case .failed(let reason): return "Ошибка: \(reason)"
        }
    }
}

// MARK: - GamepadSender

extension SessionController: GamepadSender {
    public func sendGamepadState(_ state: GamepadState) {
        session?.send(gamepadState: state)
    }
}