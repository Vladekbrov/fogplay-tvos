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
    /// Игры «Моей библиотеки» (`GET /api/content/library/`).
    @Published public private(set) var libraryGames: [FogplayGame] = []
    @Published public private(set) var libraryStatusText: String = ""
    /// Номер телефона профиля (показывается в «Профиле»).
    @Published public private(set) var phoneNumber: String = ""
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
    /// Метрики на экране стрима (пинг, fps, дропы, разрешение).
    @Published public private(set) var metricsEnabled = false
    /// Меню сессии поверх стрима (открывается кнопкой «Назад» на пульте).
    @Published public private(set) var streamMenuOpen = false
    /// Компьютеры для выбранной игры (экран выбора, как на сайте).
    @Published public private(set) var computers: [FogplayComputer] = []
    /// Активные сессии — занятые компьютеры, которые можно освободить.
    @Published public private(set) var activeSessions: [FogplaySession] = []
    /// Фильтры списка компьютеров: облачные сейвы / свой Steam-аккаунт /
    /// нужен ли Steam на самом компьютере.
    @Published public private(set) var savesFilter: ComputerFilter = .any
    @Published public private(set) var steamFilter: ComputerFilter = .any
    @Published public private(set) var steamGameFilter: ComputerFilter = .any
    /// Три плитки авто-подбора, как на сайте (лучшая цена / выбор геймеров /
    /// мощный).
    @Published public private(set) var autoCandidates: AutoCandidates?
    @Published public private(set) var streamMetrics = StreamMetrics()
    /// Масштаб видео: true - на весь экран, false - по рамке.
    @Published public private(set) var videoFill = true

    // MARK: - Зависимости

    public let auth: AuthStore
    public let api: APIClient
    public let input: GameControllerInput

    private var session: RemotePlaySession?
    private var rtcClient: RTCClient?
    private let rtcFactory: () -> RTCClient
    private let log: (String) -> Void

    /// Таймер самопроверки лог-сервера. Держим ссылку, чтобы погасить его в
    /// `deinit`: `Timer.scheduledTimer` живёт в run loop до конца процесса.
    private var logServerTimer: Timer?
    private var pingTimer: Timer?
    /// Библиотека уже загружена — не грузим повторно при каждом входе.
    private var libraryLoaded = false
    private var metricsTimer: Timer?
    /// Время отправки пингов (ts -> момент отправки) для измерения RTT.
    private var lastPingSentAt: [Int64: TimeInterval] = [:]
    /// Поверхность рендера, отданная SwiftUI до появления RTC-клиента.
    /// Во время `.connecting` экран стрима уже показан, а `rtcClient`
    /// создаётся только после ответа сервера — без повторного attach видео
    /// не появится вовсе.
    private weak var pendingVideoView: UIView?
    /// Поколение попытки подключения: `startStream` и `stopStream` двигают
    /// счётчик, а выполняющаяся задача старта проверяет его перед каждым
    /// шагом. Так повторный тап «Играть» не создаёт вторую сессию (и второй
    /// заказ), а «Завершить» во время подключения не оставляет UI в
    /// подвешенном состоянии.
    private var streamGeneration = 0

    // MARK: - Init

    public init(
        auth: AuthStore = AuthStore(),
        transport: APITransport = URLSessionTransport(),
        rtcFactory: @escaping () -> RTCClient = { StubRTCClient() },
        log: @escaping (String) -> Void = { AppLogger.shared.log($0, level: .debug, category: LogCategory.signaling) }
    ) {
        self.auth = auth
        // Запись о сбое прошлого запуска: файл пишется ещё до старта журнала,
        // поэтому читаем его первым делом — иначе причина прошлого падения
        // снова потеряется и в браузере, и в выгрузке журнала.
        CrashReporter.ingestPreviousCrash()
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
        self.logServerTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) {
            [weak self] _ in
            self?.testLogServer()
        }

        input.sender = self
        if auth.isAuthorized {
            self.phase = .catalog
            self.loadGames()
        }
    }

    deinit {
        // Всё, что трогает run loop (Timer) и объекты сессии, гасим на главной
        // очереди: deinit может произойти на любом потоке, а invalidate()
        // у таймера, висящего на RunLoop.main, разрешён только с неё.
        let timer = logServerTimer
        let input = self.input
        let session = self.session
        self.session = nil
        let teardown = {
            timer?.invalidate()
            input.stop()
            session?.disconnect()
        }
        if Thread.isMainThread {
            teardown()
        } else {
            DispatchQueue.main.async(execute: teardown)
        }
    }

    /// Выполняет блок на главной очереди: синхронно, если мы уже на ней, и
    /// асинхронно — иначе.
    ///
    /// Зачем: делегатные колбэки приходят из разных потоков (STOMP-приём,
    /// сигналинг WebRTC, GameController), а мутировать `@Published` и
    /// состояние сессии можно только с главной очереди. Синхронный путь
    /// сохраняет порядок событий, когда колбэк и так на главной очереди.
    private func onMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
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
        /// Включить/выключить метрики на экране стрима.
    public func toggleMetrics() {
        onMain { [weak self] in
            guard let self = self else { return }
            self.metricsEnabled.toggle()
            AppLogger.shared.info(
                "ui: метрики на экране: \(self.metricsEnabled ? "вкл" : "выкл")",
                category: LogCategory.ui
            )
        }
    }

    /// Масштаб видео: на весь экран или по рамке.
    public func toggleVideoFill() {
        onMain { [weak self] in
            guard let self = self else { return }
            self.videoFill.toggle()
        }
    }

    /// Меню сессии поверх стрима: открывается/закрывается кнопкой «Назад»
    /// на пульте. Обработка на уровне приложения — иначе tvOS уводит
    /// приложение на главный экран при нажатии B.
    public func toggleStreamMenu() {
        onMain { [weak self] in
            guard let self = self else { return }
            guard self.phase == .streaming || self.phase == .connecting else { return }
            self.streamMenuOpen.toggle()
        }
    }

    public func closeStreamMenu() {
        onMain { [weak self] in
            self?.streamMenuOpen = false
        }
    }

    /// Запуск пинга и сбора метрик (вызывается при подключении сигналинга).
    private func startStreamMetrics() {
        stopStreamMetrics()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let ts = Int64(Date.timeIntervalSinceReferenceDate * 1000)
            self.lastPingSentAt[ts] = Date.timeIntervalSinceReferenceDate
            if self.lastPingSentAt.count > 20 { self.lastPingSentAt.removeAll() }
            self.session?.send(.ping(timestamp: ts))
        }
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.rtcClient?.fetchVideoStatistics { [weak self] stats in
                self?.onMain {
                    self?.streamMetrics.fps = stats.fps
                    self?.streamMetrics.frameDrops = stats.frameDrops
                    if stats.width > 0 && stats.height > 0 {
                        self?.streamMetrics.resolution = "\(stats.width)×\(stats.height)"
                    }
                }
            }
        }
    }

    private func stopStreamMetrics() {
        pingTimer?.invalidate()
        pingTimer = nil
        metricsTimer?.invalidate()
        metricsTimer = nil
        lastPingSentAt.removeAll()
    }

public func testLogServer() {
        onMain { [weak self] in
            self?.logServerStatus = "проверяю…"
        }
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
        onMain { [weak self] in
            self?.journalUploadStatus = "выгружаю журнал…"
        }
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
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let response = try await self.api.submitPhone(
                    PhoneSubmitRequest(phone: digits, appId: self.auth.appId, deviceId: self.auth.deviceId)
                )
                self.isBusy = false
                switch response.form {
                case "otp":
                    self.phase = .otp(phone: digits)
                    self.phoneNumber = digits
                    self.statusText = "Код отправлен по SMS"
                case "captcha":
                    self.errorText = "Сервер запросил капчу — в порте она не поддерживается"
                default:
                    self.errorText = "Сервер не принял номер (invalidCount=\(response.invalidCount ?? 0))"
                }
            } catch {
                self.isBusy = false
                self.errorText = self.describe(error)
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
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let response = try await self.api.submitOTP(
                    OtpSubmitRequest(code: digits, deviceId: self.auth.deviceId,
                                     deviceName: self.auth.deviceName, appId: self.auth.appId)
                )
                self.isBusy = false
                if response.success, let token = response.token, !token.isEmpty {
                    self.auth.token = token
                    self.statusText = "Авторизация выполнена"
                    self.phase = .catalog
                    self.loadGames()
                } else if response.form == "otp" {
                    self.errorText = "Неверный код, попробуйте снова"
                } else {
                    self.errorText = "Сервер не выдал токен"
                }
            } catch {
                self.isBusy = false
                self.errorText = self.describe(error)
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
        libraryGames = []
        libraryLoaded = false
        phoneNumber = ""
        selectedGame = nil
        statusText = ""
        errorText = nil
        phase = .login
    }

    /// Убирает сообщение об ошибке с экрана (её показывает пользователь).
    public func clearError() {
        onMain { [weak self] in
            self?.errorText = nil
        }
    }

    // MARK: - Библиотека

    /// «Моя библиотека»: `GET /api/content/library/` со всеми страницами.
    public func loadLibrary() {
        guard !libraryLoaded else { return }
        isBusy = true
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                var all: [FogplayGame] = []
                var page = 1
                while page <= 20 {
                    let batch = try await self.api.library(page: page)
                    all.append(contentsOf: batch)
                    if batch.isEmpty { break }
                    page += 1
                }
                self.libraryGames = all
                self.libraryLoaded = true
                self.libraryStatusText = all.isEmpty ? "Библиотека пуста" : "Игр: \(all.count)"
                self.isBusy = false
            } catch {
                self.isBusy = false
                self.libraryStatusText = "Не удалось загрузить библиотеку"
            }
        }
    }

    // MARK: - Каталог

    public func loadGames() {
        isBusy = true
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                // Полный каталог: без фильтра по геймпаду и со всеми
                // страницами (сайт отдаёт весь список, а не только игры
                // с геймпадом).
                var all: [FogplayGame] = []
                var page = 1
                while page <= 20 {
                    let batch = try await self.api.games(page: page, pageSize: 60)
                    all.append(contentsOf: batch)
                    if batch.isEmpty { break }
                    page += 1
                }
                self.games = all
                self.isBusy = false
                self.statusText = all.isEmpty ? "Каталог пуст" : "Игр: \(all.count)"
            } catch {
                self.isBusy = false
                self.errorText = self.describe(error)
            }
        }
    }

    // MARK: - Сессия

    // MARK: - Выбор компьютера (как на сайте)

    /// Фильтр списка компьютеров: любой / да / нет.
    public enum ComputerFilter: Int, CaseIterable, Equatable {
        case any, yes, no

        public var label: String {
            switch self {
            case .any: return "любые"
            case .yes: return "да"
            case .no: return "нет"
            }
        }

        /// Значение для query-параметра; `nil` — параметр не отправляется.
        var apiValue: Int? {
            switch self {
            case .any: return nil
            case .yes: return 1
            case .no: return 0
            }
        }
    }

    /// Загрузка компьютеров для игры с текущими фильтрами.
    public func loadComputers(gameId: Int) {
        isBusy = true
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let json = try await self.api.computers(
                    gameId: gameId,
                    save: self.savesFilter.apiValue,
                    steamacc: self.steamFilter.apiValue,
                    hasStoreAccount: self.steamFilter == .any ? nil : 1
                )
                let list = FogplayComputer.parseArray(json)
                // «Нужен Steam» — клиентский фильтр: в API такого параметра
                // нет, отсеиваем по need_steam_account сами.
                let filtered: [FogplayComputer]
                switch self.steamGameFilter {
                case .yes: filtered = list.filter { $0.needSteamAccount }
                case .no: filtered = list.filter { !$0.needSteamAccount }
                case .any: filtered = list
                }
                self.computers = filtered
                self.isBusy = false
                self.statusText = list.isEmpty ? "компьютеров нет" : "компьютеров: \(list.count)"
            } catch {
                self.isBusy = false
                self.errorText = self.describe(error)
            }
        }
    }

    /// Загрузка трёх плиток авто-подбора (`/api/content/computer-auto/`).
    public func loadAutoCandidates(gameId: Int) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if let candidates = try? await self.api.computerAuto(
                gameId: gameId,
                steamacc: self.steamFilter.apiValue
            ) {
                self.autoCandidates = candidates
            }
        }
    }

    public func setSavesFilter(_ filter: ComputerFilter) {
        onMain { [weak self] in self?.savesFilter = filter }
    }

    public func setSteamFilter(_ filter: ComputerFilter) {
        onMain { [weak self] in self?.steamFilter = filter }
    }

    public func setSteamGameFilter(_ filter: ComputerFilter) {
        onMain { [weak self] in self?.steamGameFilter = filter }
    }

    /// Актуальные сессии (занятые компьютеры).
    public func refreshActiveSessions() {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if let sessions = try? await self.api.activeSessions() {
                self.activeSessions = sessions
            }
        }
    }

    /// Завершить сессию и освободить компьютер
    /// (`POST /api/order/finish-session/?hash=`).
    public func finishActiveSession(hash: String) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let result = try await self.api.finishSession(hash: hash)
                AppLogger.shared.info(
                    "finish-session hash=\(hash) success=\(result.success)",
                    category: LogCategory.session
                )
                self.activeSessions.removeAll { $0.hash == hash }
            } catch {
                self.errorText = self.describe(error)
            }
        }
    }

    // MARK: - Старт стрима

    private func canStartStream() -> Bool {
        if phase != .connecting && phase != .streaming { return true }
        AppLogger.shared.warning(
            "startStream: уже запускается - второй старт игнорируется",
            category: LogCategory.ui
        )
        return false
    }

    /// Подготовка перед стартом: возвращает номер поколения.
    @discardableResult
    private func prepareStream(game: FogplayGame) -> Int {
        selectedGame = game
        phase = .connecting
        errorText = nil
        statusText = "готовим сессию:"
        isBusy = true
        streamGeneration += 1
        return streamGeneration
    }

    /// Старт стрима на выбранном компьютере (из экрана выбора).
    /// Старт стрима по кандидату авто-подбора (плитка «Лучшая цена» /
    /// «Выбор геймеров» / «Мощный» — три списка из computer-auto).
    public func startStream(_ game: FogplayGame, auto candidate: AutoCandidate, steamAccount: Bool) {
        let stub = FogplayComputer(
            id: candidate.computerId,
            name: "авто-подбор",
            price: nil,
            priceWithDiscount: nil,
            tariffId: candidate.tariffId,
            cpu: nil,
            gpu: nil,
            saveSupport: nil,
            needSteamAccount: false,
            isCompatibleVersion: true
        )
        startStream(game, computer: stub, steamAccount: steamAccount)
    }

    public func startStream(_ game: FogplayGame, computer: FogplayComputer, steamAccount: Bool) {
        guard canStartStream() else { return }
        AppLogger.shared.info(
            "startStream: \"\(game.name)\" (id=\(game.id)) компьютер \(computer.name) steam=\(steamAccount)",
            category: LogCategory.ui
        )
        let generation = prepareStream(game: game)
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            await self.beginSession(game: game, computer: computer,
                                    steamAccount: steamAccount, generation: generation)
        }
    }

    /// Запасной путь без экрана выбора: первый подходящий компьютер.
    public func startStream(_ game: FogplayGame) {
        guard canStartStream() else { return }
        AppLogger.shared.info(
            "startStream: \"\(game.name)\" (id=\(game.id)) - авто-выбор компьютера",
            category: LogCategory.ui
        )
        let generation = prepareStream(game: game)
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let json = try await self.api.computers(gameId: game.id)
                guard generation == self.streamGeneration else {
                    AppLogger.shared.info(
                        "startStream: поколение устарело при выборе компьютера",
                        category: LogCategory.session
                    )
                    return
                }
                let list = FogplayComputer.parseArray(json)
                guard let target = list.first(where: { $0.isCompatibleVersion }) else {
                    throw SessionError.failed("нет подходящих компьютеров")
                }
                self.statusText = "выбираем компьютер:"
                AppLogger.shared.info(
                    "выбран компьютер: id=\(target.id) name=\(target.name) needSteamAccount=\(target.needSteamAccount)",
                    category: LogCategory.session
                )
                await self.beginSession(game: game, computer: target,
                                        steamAccount: false, generation: generation)
            } catch {
                self.isBusy = false
                AppLogger.shared.error(
                    "startStream failed → back to menu: \(self.describe(error))",
                    category: LogCategory.session
                )
                self.errorText = self.describe(error)
                self.phase = .catalog
            }
        }
    }

    /// Общее тело старта: активные сессии → order/create → опрос
    /// order/status → сигналинг.
    @MainActor
    private func beginSession(game: FogplayGame, computer: FogplayComputer,
                              steamAccount: Bool, generation: Int) async {
        do {
            // Если активная сессия уже есть — подключаемся к ней
            // вместо нового заказа: каждый order/create создаёт
            // заказ и списывает деньги.
            if let active = try? await api.activeSessions(), let existing = active.first {
                guard generation == streamGeneration else { return }
                AppLogger.shared.info(
                    "найдена активная сессия \(existing.hash) — подключаемся к ней",
                    category: LogCategory.session
                )
                isBusy = false
                connectSignaling(sessionId: existing.hash)
                return
            }

            let order = try await api.createOrder(CreateOrderRequest(
                computerId: computer.id,
                tariffId: computer.tariffId,
                app: auth.appId,
                version: Self.clientVersion,
                deviceManufacturer: "Apple",
                deviceBrand: "Apple",
                deviceModel: auth.deviceName,
                deviceUID: auth.deviceId,
                isTV: 1,
                gameId: game.id,
                steamAcc: steamAccount ? 1 : nil,
                gamepadType: "gamepad",
                gamepadModel: "Siri Remote",
                network: "wifi"
            ))
            guard generation == streamGeneration else {
                AppLogger.shared.info(
                    "startStream: поколение устарело после order/create",
                    category: LogCategory.session
                )
                return
            }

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
                    guard generation == streamGeneration else { return }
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

            throw SessionError.failed(Self.noSessionReason(order: order, computer: computer))
        } catch {
            isBusy = false
            AppLogger.shared.error(
                "startStream failed → back to menu: \(describe(error))",
                category: LogCategory.session
            )
            errorText = describe(error)
            phase = .catalog
        }
    }

    public func stopStream() {
        onMain { [weak self] in
            guard let self = self else { return }
            self.teardownStream()
        }
    }

    /// Полный разбор стрима. Вызывается только на главной очереди.
    private func teardownStream() {
        // Двигаем поколение: выполняющаяся задача старта обрывётся на
        // ближайшей проверке и не создаст новую сессию после «Завершить».
        streamGeneration += 1
        session?.disconnect()
        session = nil
        rtcClient?.close()
        rtcClient = nil
        input.stop()
        stopStreamMetrics()
        isGamepadConnected = false
        isBusy = false
        pendingVideoView = nil
        if phase == .streaming || phase == .connecting {
            phase = .catalog
        }
    }

    private func connectSignaling(sessionId: String) {
        AppLogger.shared.info("connectSignaling: sessionId=\(sessionId)", category: LogCategory.session)
        // Страховка: если прошлая сессия ещё жива, гасим её до создания
        // новой — иначе два STOMP-соединения и два PeerConnection работают
        // одновременно.
        session?.disconnect()
        session = nil
        rtcClient?.close()
        rtcClient = nil

        let client = rtcFactory()
        rtcClient = client
        (client as? DataChannelSink)?.onDataMessage = { [weak self] text in
            Task { @MainActor in
                self?.handleDataMessage(text)
            }
        }
        // Экран стрима показывается уже во время `.connecting`, то есть
        // SwiftUI могла отдать поверхность рендера до появления клиента.
        attachPendingVideoView()

        let options = RemotePlaySession.Options(
            sessionId: sessionId,
            controlOnly: false,
            relayOnly: false,
            gamepad: true,
            isPS: false,
            // Android предпочитает H265; если offer сервера его не содержит,
            // мангнг не сломает SDP — PT просто не переместится.
            preferredVideoCodec: "H264"
        )

        let stomp = StompWebSocketClient(url: APIEndpoint.signalingWebSocketURL, log: log)
        let session = RemotePlaySession(options: options, stomp: stomp, rtc: client)
        session.delegate = self
        self.session = session
        session.start()

        input.start()
        startStreamMetrics()
        statusText = "Подключаемся к сигналингу…"
    }

    // MARK: - Ввод

    /// Поверхность рендера видео из SwiftUI (`UIViewRepresentable.makeUIView`).
    ///
    /// Вызывается во время `.connecting`, когда RTC-клиента ещё нет: запоминаем
    /// поверхность и прикрепляем её, как только клиент появится.
    public func attachVideoView(_ view: UIView) {
        onMain { [weak self] in
            guard let self = self else { return }
            self.pendingVideoView = view
            if let client = self.rtcClient as? VideoRenderTarget {
                client.attachVideoView(view)
            }
        }
    }

    /// Прикрепляет запомненную поверхность к текущему клиенту (если есть).
    private func attachPendingVideoView() {
        guard let view = pendingVideoView,
              let client = rtcClient as? VideoRenderTarget else { return }
        client.attachVideoView(view)
    }

    public func sendText(_ text: String) {
        onMain { [weak self] in
            guard let self = self else { return }
            for character in text {
                self.session?.send(.unicodeInput(String(character)))
            }
        }
    }

    public func sendCharacter(_ character: Character) {
        onMain { [weak self] in
            guard let self = self else { return }
            if let press = KeyPress.from(character: character) {
                self.session?.send(press.keydown)
                self.session?.send(press.keyup)
            } else {
                self.session?.send(.unicodeInput(String(character)))
            }
        }
    }

    private func handleDataMessage(_ text: String) {
        guard let message = DataChannelMessage.parse(text) else { return }
        switch message {
        case .ping(let timestamp):
            // Отвечаем на пинг сервера тем же ts (`lh/c.java`).
            session?.send(.ping(timestamp: timestamp))
        case .pong(let timestamp):
            // Наш пинг: запоминаем время отправки по ts.
            if let sentAt = lastPingSentAt[timestamp] {
                lastPingSentAt.removeValue(forKey: timestamp)
                let rtt = Int((Date.timeIntervalSinceReferenceDate - sentAt) * 1000)
                onMain { self.streamMetrics.ping = max(0, rtt) }
            }
        case .stats(let fps, let preset, let resolutions, let encodeFull, let gpu):
            var updated = StreamStats()
            updated.fps = fps
            updated.preset = preset
            if let first = resolutions.first {
                updated.resolution = "\(first.0)×\(first.1)"
            }
            updated.encodeFull = encodeFull ?? 0
            updated.gpuUsage = gpu ?? 0
            stats = updated
            onMain {
                self.streamMetrics.fps = fps
                if let first = resolutions.first {
                    self.streamMetrics.resolution = "\(first.0)×\(first.1)"
                }
            }
        default:
            break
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
    private static func noSessionReason(order: CreateOrderBody, computer: FogplayComputer) -> String {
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

/// Метрики для оверлея на экране стрима.
public struct StreamMetrics: Equatable {
    public var ping: Int = 0
    public var fps: Int = 0
    public var frameDrops: Int = 0
    public var resolution: String = ""

    public init(ping: Int = 0, fps: Int = 0, frameDrops: Int = 0, resolution: String = "") {
        self.ping = ping
        self.fps = fps
        self.frameDrops = frameDrops
        self.resolution = resolution
    }
}

// MARK: - RemotePlaySessionDelegate

extension SessionController: RemotePlaySessionDelegate {

    // Колбэки приходят с разных потоков (приём STOMP, сигналинг WebRTC),
    // поэтому мутации `@Published` и переходы фаз всегда через главную
    // очередь. Ошибку показываем и возвращаемся в каталог: иначе UI
    // навсегда остаётся на экране «Подключаемся…» после мёртвой сессии.
    public func remotePlaySession(_ session: RemotePlaySession, didChangeState state: RemotePlaySession.State) {
        onMain { [weak self] in
            guard let self = self else { return }
            self.sessionState = state
            self.statusText = Self.describe(state: state)
            switch state {
            case .streaming:
                self.phase = .streaming
            case .failed(let reason):
                self.errorText = reason
                self.isBusy = false
                if self.phase == .streaming || self.phase == .connecting {
                    self.phase = .catalog
                }
            case .finished:
                self.input.stop()
                self.isGamepadConnected = false
                self.isBusy = false
                if self.phase == .streaming || self.phase == .connecting {
                    self.phase = .catalog
                }
            default:
                break
            }
        }
    }

    public func remotePlaySessionDidStartStreaming(_ session: RemotePlaySession) {
        onMain { [weak self] in
            guard let self = self else { return }
            self.phase = .streaming
            self.statusText = "Стрим идёт"
            self.isBusy = false
            // Поверхность рендера могла прийти раньше клиента.
            self.attachPendingVideoView()
        }
    }

    public func remotePlaySession(_ session: RemotePlaySession, didFailWithError error: Error) {
        onMain { [weak self] in
            guard let self = self else { return }
            self.errorText = self.describe(error)
            self.isBusy = false
            // Сессия мертва: освобождаем PeerConnection и видео-рендерер,
            // иначе они висят до следующего stopStream().
            self.teardownStream()
        }
    }

    public func remotePlaySession(_ session: RemotePlaySession, didReceiveInfo info: String) {
        onMain { [weak self] in
            self?.statusText = info
        }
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
    // Опрос геймпада идёт по таймеру на главной очереди, но GameController
    // может дёрнуть и из другого места — поэтому hop на главную.
    public func sendGamepadState(_ state: GamepadState) {
        onMain { [weak self] in
            self?.session?.send(gamepadState: state)
        }
    }
}