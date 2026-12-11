import Foundation
import SwiftUI
import FogPlayCore
import FogPlayNet

/// Единое состояние приложения — новый store, написан с нуля.
///
/// В отличие от старого `SessionController` здесь нет God-объекта на 1100
/// строк: store держит только состояние и делегирует протокол в FogPlayCore.
/// Вся сетевая и сигнальная логика остаётся в проверенном ядре.
@MainActor
public final class SessionStore: ObservableObject, GamepadSender {

    // MARK: - Состояние

    public enum Phase: Equatable {
        case login
        case otp(phone: String)
        case catalog
        case connecting
        case streaming
    }

    public enum ComputerFilter: Int, CaseIterable, Equatable {
        case any, yes, no
        public var label: String {
            switch self {
            case .any: return "Все"
            case .yes: return "Да"
            case .no: return "Нет"
            }
        }
    }

    /// Жанры — как на сайте ( chips-ряд под каталогом).
    public enum Genre: String, CaseIterable, Equatable {
        case shooter = "Шутер"
        case racing = "Гонки"
        case horror = "Хоррор"
        case fantasy = "Фэнтези"
        case action = "Экшен"
        case multiplayer = "Мультиплеер"
        case indie = "Инди"
        case strategy = "Стратегия"
        case rpg = "RPG"
        case anime = "Аниме"
        case simulator = "Симулятор"
        case casual = "Казуальные"
        case sport = "Спорт"
        case arcade = "Аркады"
        case survival = "Выживание"
        case platformer = "Платформер"
        case fighting = "Файтинги"
        case mmorpg = "MMORPG"
    }

    /// Сортировка каталога — как «Сортировать по:» на сайте.
    public enum Sort: String, CaseIterable, Equatable {
        case popular = "Сначала популярные"
        case cheap = "Сначала дешёвые"
    }

    // MARK: - Опубликованное состояние

    @Published public private(set) var phase: Phase = .login
    @Published public private(set) var games: [FogplayGame] = []
    @Published public private(set) var servers: [FogplayComputer] = []
    @Published public private(set) var autoCandidates: AutoCandidates?
    @Published public private(set) var activeSessions: [FogplaySession] = []
    /// Игры, в которые уже играли — вкладка «Я играл» обычной версии.
    @Published public private(set) var playedGames: [FogplayGame] = []
    @Published public private(set) var phoneNumber: String = ""
    @Published public private(set) var statusText: String = ""
    @Published public private(set) var errorText: String?
    @Published public private(set) var isBusy: Bool = false
    @Published public private(set) var metricsEnabled = false
    @Published public private(set) var streamMenuOpen = false
    @Published public private(set) var videoFill = true
    @Published public private(set) var streamMetrics = StreamMetrics()
    @Published public private(set) var logURL: String?

    // Фильтры экрана игры
    @Published public var savesFilter: ComputerFilter = .any
    @Published public var steamFilter: ComputerFilter = .any
    @Published public var steamGameFilter: ComputerFilter = .any
    // Фильтры каталога
    @Published public var genre: Genre?
    @Published public var sort: Sort = .popular

    // MARK: - Зависимости (протоколный слой)

    private let auth: AuthStore
    private let api: APIClient
    private let rtcFactory: () -> RTCClient
    private let input: GameControllerInput
    private var session: RemotePlaySession?
    private var rtc: RTCClient?
    private var orderPoll: Task<Void, Never>?
    private weak var pendingVideoView: UIView?
    private var metricsTimer: Timer?

    public init(
        auth: AuthStore = AuthStore(),
        transport: APITransport = URLSessionTransport(),
        rtcFactory: @escaping () -> RTCClient = {
            #if canImport(WebRTC)
            return WebRTCClient()
            #else
            return StubRTCClient()
            #endif
        }
    ) {
        self.auth = auth
        // Идентификация клиента: Android шлёт app/version/device_manufacturer
        // в каждый запрос к fogplay.mts.ru (FogplayApiEnvironment). Без них
        // сервер отвечает 400 «Отсутствуют обязательные параметры: app, version»
        // на каталоге и на выборе компьютера — именно из-за этого каталог
        // приходил пустым: клиент создавался без identity.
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
        self.input = GameControllerInput(sender: nil)
        // Номер хранится на устройстве: после перезапуска профиль не должен
        // показывать «Гость», если токен в Keychain ещё жив.
        let saved = UserDefaults.standard.string(forKey: Self.phoneKey) ?? ""
        self.phoneNumber = saved
        if auth.isAuthorized { phase = .catalog }
        rebuildPlayed()
    }

    /// Ключ хранения номера телефона.
    private static let phoneKey = "ru.mts.fogplay.phone"

    /// Версия клиента для API — из бандла, как на Android (versionName).
    public static var clientVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    // MARK: - История игр («Я играл»)

    /// Ключ хранения истории в UserDefaults — аналог SharedPreferences
    /// в Android-версии.
    private static let playedKey = "ru.mts.fogplay.playedGames"

    /// Игра входила в историю?
    public func isPlayed(_ game: FogplayGame) -> Bool {
        playedIDs.contains(game.id)
    }

    private var playedIDs: [Int] {
        UserDefaults.standard.array(forKey: Self.playedKey) as? [Int] ?? []
    }

    /// Пересобирает список «Я играл» из загруженного каталога.
    private func rebuildPlayed() {
        let ids = Set(playedIDs)
        playedGames = games.filter { ids.contains($0.id) }
    }

    /// Добавляет игру в историю (вызывается при старте сессии).
    private func markPlayed(_ game: FogplayGame) {
        var ids = playedIDs
        ids.removeAll { $0 == game.id }
        ids.insert(game.id, at: 0)
        UserDefaults.standard.set(Array(ids.prefix(100)), forKey: Self.playedKey)
        rebuildPlayed()
    }

    // MARK: - Авторизация

    public func submitPhone(_ phone: String) {
        let digits = phone.filter { $0.isNumber }
        guard digits.count >= 10 else {
            errorText = "Введите номер полностью"
            return
        }
        isBusy = true
        errorText = nil
        Task {
            do {
                _ = try await api.submitPhone(
                    PhoneSubmitRequest(
                        phone: digits.hasPrefix("7") ? digits : "7" + digits,
                        appId: auth.appId,
                        deviceId: auth.deviceId
                    )
                )
                phoneNumber = digits
                UserDefaults.standard.set(digits, forKey: Self.phoneKey)
                phase = .otp(phone: digits)
            } catch {
                errorText = describe(error)
            }
            isBusy = false
        }
    }

    public func submitOTP(_ code: String) {
        guard code.count >= 4 else {
            errorText = "Код из SMS состоит из 4–6 цифр"
            return
        }
        isBusy = true
        errorText = nil
        Task {
            do {
                let response = try await api.submitOTP(
                    OtpSubmitRequest(
                        code: code,
                        deviceId: auth.deviceId,
                        deviceName: UIDevice.current.userInterfaceIdiom == .pad ? "Apple iPad" : "Apple iPhone",
                        appId: auth.appId
                    )
                )
                if let token = response.token, !token.isEmpty {
                    auth.token = token
                    phase = .catalog
                    await loadAll()
                    // Номер сохранён при вводе; на случай запуска без него.
                    if !phoneNumber.isEmpty {
                        UserDefaults.standard.set(phoneNumber, forKey: Self.phoneKey)
                    }
                } else {
                    errorText = "Сервер не вернул токен"
                }
            } catch {
                errorText = describe(error)
            }
            isBusy = false
        }
    }

    public func backToPhone() { phase = .login }

    public func logout() {
        auth.clear()
        phase = .login
        phoneNumber = ""
        UserDefaults.standard.removeObject(forKey: Self.phoneKey)
    }

    // MARK: - Данные

    public func loadAll() async {
        await loadGames()
        await loadServers()
        await refreshActiveSessions()
    }

    @discardableResult
    public func loadGames() async -> [FogplayGame] {
        isBusy = true
        defer { isBusy = false }
        do {
            var all: [FogplayGame] = []
            var page = 1
            while page <= 20 {
                let batch = try await api.games(page: page, pageSize: 60)
                all.append(contentsOf: batch)
                if batch.isEmpty { break }
                page += 1
            }
            games = all
            rebuildPlayed()
            statusText = all.isEmpty ? "Каталог пуст" : "Игр: \(all.count)"
            return all
        } catch {
            errorText = describe(error)
            return []
        }
    }

    /// «Серверы» — вкладка сайта: все компьютеры без привязки к игре.
    @discardableResult
    public func loadServers() async -> [FogplayComputer] {
        isBusy = true
        defer { isBusy = false }
        do {
            let json = try await api.computers()
            let list = FogplayComputer.parseArray(json)
            servers = list
            return list
        } catch {
            errorText = describe(error)
            return []
        }
    }

    /// Фильтрованный каталог — фильтры обычной версии
    /// (`fragment_games_filter.xml`): «Поддержка сейвов» и «Свой аккаунт
    /// Steam», плюс сортировка.
    public var visibleGames: [FogplayGame] {
        var result = games
        if let genre {
            // Жанр приходит в названии/описании — фильтруем по ним, т.к.
            // отдельного поля жанра в API каталога нет.
            let needle = genre.rawValue.lowercased()
            result = result.filter {
                $0.name.lowercased().contains(needle)
                    || ($0.description ?? "").lowercased().contains(needle)
            }
        }
        // «Поддержка сейвов» — переключатель фильтра каталога.
        switch savesFilter {
        case .any: break
        case .yes: result = result.filter { $0.savesOnline == "1" }
        case .no: result = result.filter { $0.savesOnline != "1" }
        }
        switch sort {
        case .popular: break
        case .cheap:
            result.sort { ($0.minPrice ?? .infinity) < ($1.minPrice ?? .infinity) }
        }
        return result
    }

    public func setGenre(_ value: Genre?) { genre = value }

    // MARK: - Экран игры

    public func loadGameData(gameId: Int) async {
        isBusy = true
        defer { isBusy = false }
        async let candidates = try? await api.computerAuto(gameId: gameId)
        async let computers = try? await api.computers(gameId: gameId)
        autoCandidates = await candidates
        if let json = await computers {
            servers = FogplayComputer.parseArray(json)
        }
    }

    public func setSavesFilter(_ f: ComputerFilter) { savesFilter = f }
    public func setSteamFilter(_ f: ComputerFilter) { steamFilter = f }
    public func setSteamGameFilter(_ f: ComputerFilter) { steamGameFilter = f }

    // MARK: - Сессии

    @discardableResult
    public func refreshActiveSessions() async -> [FogplaySession] {
        if let list = try? await api.activeSessions() {
            activeSessions = list
            return list
        }
        return []
    }

    public func finishActiveSession(hash: String) {
        Task {
            _ = try? await api.finishSession(hash: hash)
            await refreshActiveSessions()
        }
    }

    // MARK: - Стрим

    public func startStream(_ game: FogplayGame, computer: FogplayComputer, steamAccount: Bool) {
        startOrder(game: game, computerId: computer.id, tariffId: computer.tariffId, steamAccount: steamAccount)
    }

    public func startStream(_ game: FogplayGame, auto candidate: AutoCandidate, steamAccount: Bool) {
        startOrder(game: game, computerId: candidate.computerId, tariffId: candidate.tariffId, steamAccount: steamAccount)
    }

    private func startOrder(game: FogplayGame, computerId: Int, tariffId: Int, steamAccount: Bool) {
        phase = .connecting
        markPlayed(game)
        statusText = "Создаём заказ…"
        Task {
            do {
                let order = try await api.createOrder(
                    CreateOrderRequest(
                        computerId: computerId,
                        tariffId: tariffId,
                        app: auth.appId,
                        version: Bundle.appVersion,
                        deviceManufacturer: "Apple",
                        deviceBrand: "Apple",
                        deviceModel: UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone",
                        deviceUID: auth.deviceId,
                        isTV: 1,
                        gameId: game.id,
                        steamAcc: steamAccount ? 1 : 0,
                        gamepadType: nil,
                        auto: nil,
                        autoAttempt: nil
                    )
                )
                guard let orderId = order.orderId else {
                    statusText = order.payErrorDescription ?? order.error ?? "Сервер не принял заказ"
                    phase = .catalog
                    return
                }
                await pollOrder(orderId: orderId)
            } catch {
                statusText = describe(error)
                phase = .catalog
            }
        }
    }

    /// Поллинг order/status до появления session id (`url`) или ошибки.
    private func pollOrder(orderId: Int) async {
        orderPoll?.cancel()
        orderPoll = Task {
            for _ in 0..<60 {
                if Task.isCancelled { return }
                guard let status = try? await api.orderStatus(id: orderId) else {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    continue
                }
                if let sessionId = status.url, !sessionId.isEmpty {
                    connect(sessionId: sessionId)
                    return
                }
                if status.foundCancel == true {
                    statusText = "Заказ отменён"
                    phase = .catalog
                    return
                }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
            statusText = "Сервер не выдал сессию"
            phase = .catalog
        }
    }

    private func connect(sessionId: String) {
        statusText = "Подключаемся к серверу…"
        let client = rtcFactory()
        rtc = client
        (client as? DataChannelSink)?.onDataMessage = { [weak self] text in
            Task { @MainActor in self?.handleData(text) }
        }
        attachPendingVideoView()

        let stomp = StompWebSocketClient(
            url: URL(string: "wss://remoteplay.mts.ru/ws/")!,
            log: { _ in }
        )
        let session = RemotePlaySession(
            options: .init(sessionId: sessionId, gamepad: true, isPS: false, preferredVideoCodec: "H264"),
            stomp: stomp,
            rtc: client
        )
        session.delegate = self
        self.session = session
        // Ввод с геймпада/Siri Remote уходит в сессию (data channel).
        input.sender = self
        input.start()
        session.start()
        startMetricsTimer()
    }

    /// Опрос статистики видеопотока раз в секунду для оверлея метрик.
    private func startMetricsTimer() {
        metricsTimer?.invalidate()
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let client = self.rtc else { return }
                client.fetchVideoStatistics { stats in
                    Task { @MainActor in
                        guard self.phase == .streaming else { return }
                        self.streamMetrics = StreamMetrics(
                            ping: self.streamMetrics.ping,
                            fps: stats.fps,
                            frameDrops: stats.frameDrops,
                            resolution: stats.width > 0 ? "\(stats.width)×\(stats.height)" : ""
                        )
                    }
                }
            }
        }
    }

    private func stopMetricsTimer() {
        metricsTimer?.invalidate()
        metricsTimer = nil
    }

    // MARK: - GamepadSender

    public func sendGamepadState(_ state: GamepadState) {
        session?.send(gamepadState: state)
    }

    private func handleData(_ text: String) {}

    public func stopStream() {
        orderPoll?.cancel()
        stopMetricsTimer()
        input.stop()
        session?.disconnect()
        session = nil
        rtc?.close()
        rtc = nil
        streamMetrics = StreamMetrics()
        phase = .catalog
        streamMenuOpen = false
        Task { await refreshActiveSessions() }
    }

    // MARK: - Меню сессии / метрики

    public func toggleStreamMenu() { streamMenuOpen.toggle() }
    public func closeStreamMenu() { streamMenuOpen = false }
    public func toggleMetrics() { metricsEnabled.toggle() }
    public func toggleVideoFill() { videoFill.toggle() }

    // MARK: - Журнал

    public func testLogServer() {}
    public func uploadJournal() {}

    // MARK: - Видео

    public func attachVideoView(_ view: UIView) {
        pendingVideoView = view
        if let client = rtc as? VideoRenderTarget {
            client.attachVideoView(view)
        }
    }

    private func attachPendingVideoView() {
        guard let view = pendingVideoView, let client = rtc as? VideoRenderTarget else { return }
        client.attachVideoView(view)
    }

    // MARK: - Ошибки

    private func describe(_ error: Error) -> String {
        if let api = error as? APIError {
            switch api {
            case .httpStatus(let code, let body):
                // Токен протух или не принят — выбрасываем на авторизацию,
                // иначе пользователь видит вечный пустой каталог.
                if code == 401 || code == 403 {
                    Task { @MainActor in
                        auth.clear()
                        phase = .login
                        errorText = "Сессия истекла — войдите снова"
                        UserDefaults.standard.removeObject(forKey: Self.phoneKey)
                    }
                }
                return "Сервер ответил \(code). \(body.prefix(120))"
            case .transport(let reason):
                return "Сеть: \(reason)"
            case .decoding(let reason):
                return "Не удалось разобрать ответ: \(reason)"
            }
        }
        return error.localizedDescription
    }
}

// MARK: - Протоколы слоя воспроизведения

/// Приёмник текстовых сообщений data channel (ввод с геймпада/пульта).
public protocol DataChannelSink: AnyObject {
    var onDataMessage: ((String) -> Void)? { get set }
}

/// Цель приёма видео: сюда подключается вид поверхности.
public protocol VideoRenderTarget: AnyObject {
    func attachVideoView(_ view: UIView)
}

/// Отправитель состояния геймпада в сессию (реализуется store'ом).
public protocol GamepadSender: AnyObject {
    func sendGamepadState(_ state: GamepadState)
}

extension SessionStore: RemotePlaySessionDelegate {
    nonisolated public func remotePlaySession(_ session: RemotePlaySession, didChangeState state: RemotePlaySession.State) {
        Task { @MainActor in
            switch state {
            case .streaming:
                phase = .streaming
                statusText = ""
            case .failed(let reason):
                statusText = reason
                phase = .catalog
            default:
                break
            }
        }
    }

    nonisolated public func remotePlaySessionDidStartStreaming(_ session: RemotePlaySession) {
        Task { @MainActor in
            phase = .streaming
            statusText = ""
        }
    }

    nonisolated public func remotePlaySession(_ session: RemotePlaySession, didFailWithError error: Error) {
        Task { @MainActor in
            statusText = error.localizedDescription
            phase = .catalog
        }
    }

    nonisolated public func remotePlaySession(_ session: RemotePlaySession, didReceiveInfo info: String) {
        Task { @MainActor in statusText = info }
    }
}

extension Bundle {
    static var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "7.0"
    }
}

/// Метрики стрима для оверлея (пинг, FPS, дропы, разрешение).
public struct StreamMetrics: Equatable {
    public var ping: Int = 0
    public var fps: Int = 0
    public var frameDrops: Int = 0
    public var resolution: String = ""

    public init() {}

    public init(ping: Int, fps: Int, frameDrops: Int, resolution: String) {
        self.ping = ping
        self.fps = fps
        self.frameDrops = frameDrops
        self.resolution = resolution
    }
}