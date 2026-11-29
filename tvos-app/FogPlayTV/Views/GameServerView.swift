import SwiftUI
import FogPlayCore

/// Экран выбора сервера для игры — **отдельный раздел** стека вкладки
/// «Игры» / «Я играл»: открывается пушем по тапу на карточку, назад уводит
/// системная кнопка «Назад»/Menu на пульте (REMOTE-02).
///
/// Структура — как на сайте и в Android TV-версии (`game_servers_item__*`):
/// заголовок с рейтингом и описанием, переключатель «Свой аккаунт Steam»,
/// карточки быстрого выбора, фильтры, список серверов с пингом.
///
/// Опора: `tvos-design` (DISTANCE-01/03/06, FOCUS-01/02/05, ACCESS-01) и
/// официальный документ Apple «Adopting Liquid Glass» — стекло только на
/// функциональных карточках быстрого выбора, строки серверов это контент:
/// `DS.cardBackground`.
///
/// Фон — модификатором `.background`, не `ZStack` (ZStack ломал геометрию:
/// контент центрировался и уезжал за верхний край экрана).
struct GameServerView: View {
    @EnvironmentObject private var controller: SessionController

    let game: FogplayGame

    /// Компьютер с высоким пингом: ждёт подтверждения перед стартом.
    @State private var pendingStart: FogplayComputer?
    /// Показ справки «Как играть в Steam?».
    @State private var showSteamHelp = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.gridSpacing) {
                header
                settings
                quickChoice
                filters
                if controller.isBusy && controller.computers.isEmpty {
                    ScreenStateView(.loading)
                } else if controller.computers.isEmpty {
                    ScreenStateView(.empty("Серверы не найдены — измените фильтры")) {
                        controller.loadComputers(gameId: game.id)
                    }
                } else {
                    servers
                }
                // Занятые компьютеры — только если они есть: пустая секция
                // на 10-футовом экране это шум (DISTANCE-03).
                if !controller.activeSessions.isEmpty {
                    activeSessions
                }
            }
            .padding(.horizontal, DS.safeInset)
            .padding(.vertical, 32)
            // Нижний запас: последняя секция не срезана краем экрана.
            .padding(.bottom, 80)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .navigationTitle(game.name)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if controller.isBusy {
                    ProgressView()
                }
                Button("Обновить") { reload() }
            }
        }
        .alert("Пинг выше 100 мс", isPresented: Binding(
            get: { pendingStart != nil },
            set: { if !$0 { pendingStart = nil } }
        )) {
            Button("Отмена", role: .cancel) { pendingStart = nil }
            Button("Продолжить") {
                if let computer = pendingStart { startComputer(computer) }
                pendingStart = nil
            }
        } message: {
            Text("Пинг \(pendingStart?.bestPing ?? 0) мс — управление в игре может быть с задержкой. Рекомендуем серверы с пингом до 100 мс.")
        }
        .alert("Как играть в Steam?", isPresented: $showSteamHelp) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Для игр, которым нужен Steam, войдите в свой аккаунт Steam на сервере перед запуском. Если своего аккаунта нет — включите «Свой аккаунт Steam», и приложение подберёт сервер, где вход уже выполнен.")
        }
        .onAppear { reload() }
    }

    // MARK: - Загрузка данных экрана

    private func reload() {
        controller.refreshActiveSessions()
        controller.loadAutoCandidates(gameId: game.id)
        controller.loadComputers(gameId: game.id)
    }

    // MARK: - Заголовок игры

    /// Как на сайте: название, рейтинг Metacritic значком, чем игра управляется
    /// и облачные сейвы, затем описание.
    private var header: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            HStack(alignment: .center, spacing: DS.sectionSpacing) {
                Text(game.name)
                    .font(DS.display)
                    .lineLimit(2)

                if let score = game.metacriticScore {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(DS.brand)
                        Text("\(score)")
                            .font(DS.secondary)
                            .bold()
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityLabel("Рейтинг \(score)")
                }
            }

            HStack(spacing: 10) {
                if game.savesOnline == "1" {
                    Tag("Сейвы в облаке МТС", symbol: "icloud.and.arrow.up", tint: DS.positive)
                }
                if game.gamepad == "1" {
                    Tag("Геймпад", symbol: "gamecontroller", tint: DS.textSecondary)
                }
            }

            if let description = game.description, !description.isEmpty {
                Text(description)
                    .font(DS.body)
                    .foregroundStyle(DS.textSecondary)
                    .lineLimit(4)
                    .frame(maxWidth: 900, alignment: .leading)
            }
        }
    }

    // MARK: - Настройки

    /// Как на сайте: переключатель «Свой аккаунт Steam» и справка по Steam.
    private var settings: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            SectionHeader("Настройки")

            HStack(spacing: DS.gridSpacing) {
                Button {
                    let on = controller.steamFilter != .yes
                    controller.setSteamFilter(on ? .yes : .no)
                    controller.loadComputers(gameId: game.id)
                    controller.loadAutoCandidates(gameId: game.id)
                } label: {
                    HStack(spacing: 12) {
                        // Состояние видно и по значку, и по цвету — не только
                        // цветом (FOCUS-01/ACCESS-01).
                        Image(systemName: controller.steamFilter == .yes ? "checkmark.square.fill" : "square")
                            .font(DS.body)
                            .foregroundStyle(controller.steamFilter == .yes ? DS.brand : DS.textSecondary)
                        Text("Свой аккаунт Steam")
                            .font(DS.body)
                    }
                }
                .buttonStyle(.card)
                .accessibilityValue(controller.steamFilter == .yes ? "включено" : "выключено")

                ActionButton("Как играть в Steam?", symbol: "info.circle", style: .plain) {
                    showSteamHelp = true
                }
            }
        }
    }

    // MARK: - Быстрый выбор

    /// Три карточки авто-подбора во всю ширину — как на сайте: значок,
    /// заголовок, описание, цена. Нажатие начинает игру.
    private var quickChoice: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            SectionHeader("Быстрый выбор",
                          subtitle: "Приложение само подберёт сервер под ваш выбор")

            // Группировка стекла: на tvOS 26 карточки сливаются в одно
            // стекло, края не задваиваются между элементами.
            GlassGroup(spacing: DS.gridSpacing) {
                VStack(spacing: DS.gridSpacing) {
                    AutoPickCard(
                        title: "Лучшая цена",
                        description: "Минимальная цена за час игры",
                        symbol: "tag.fill",
                        price: candidatePrice(controller.autoCandidates?.minPrice.first)
                    ) {
                        startAuto(controller.autoCandidates?.minPrice.first)
                    }
                    AutoPickCard(
                        title: "Выбор геймеров",
                        description: "Оптимальное соотношение цены и мощности",
                        symbol: "person.3.fill",
                        price: candidatePrice(controller.autoCandidates?.optimum.first)
                    ) {
                        startAuto(controller.autoCandidates?.optimum.first)
                    }
                    AutoPickCard(
                        title: "Мощный",
                        description: "Максимальная производительность",
                        symbol: "cpu",
                        price: candidatePrice(controller.autoCandidates?.maxPower.first)
                    ) {
                        startAuto(controller.autoCandidates?.maxPower.first)
                    }
                }
            }
        }
    }

    private func candidatePrice(_ candidate: AutoCandidate?) -> String? {
        guard let candidate, let price = candidate.price, !price.isEmpty else { return nil }
        return "\(price) ₽/час"
    }

    private func startAuto(_ candidate: AutoCandidate?) {
        guard let candidate else { return }
        controller.startStream(game, auto: candidate,
                               steamAccount: controller.steamFilter == .yes)
    }

    // MARK: - Фильтры

    /// Фильтры — это параметры API компьютеров (`save`, `hasStoreAccount`),
    /// поэтому они остаются: сайт показывает то же самое тегами в строках.
    private var filters: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            SectionHeader("Фильтры")

            if game.savesOnline == "1" {
                FilterChips(
                    title: "Облачные сейвы",
                    options: SessionController.ComputerFilter.allCases.map(\.label),
                    selectedIndex: SessionController.ComputerFilter.allCases
                        .firstIndex(of: controller.savesFilter) ?? 0
                ) { index in
                    let filter = SessionController.ComputerFilter.allCases[index]
                    controller.setSavesFilter(filter)
                    controller.loadComputers(gameId: game.id)
                }
            }

            FilterChips(
                title: "Нужен Steam",
                options: SessionController.ComputerFilter.allCases.map(\.label),
                selectedIndex: SessionController.ComputerFilter.allCases
                    .firstIndex(of: controller.steamGameFilter) ?? 0
            ) { index in
                let filter = SessionController.ComputerFilter.allCases[index]
                controller.setSteamGameFilter(filter)
                controller.loadComputers(gameId: game.id)
            }
        }
    }

    // MARK: - Серверы

    private var servers: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            SectionHeader("Серверы: \(controller.computers.count)",
                          subtitle: "Пинг показан справа — до 100 мс управление комфортное")

            ForEach(controller.computers) { computer in
                ServerRow(
                    name: computer.name,
                    tags: tags(for: computer),
                    cpu: computer.cpu ?? "—",
                    gpu: computer.gpu ?? "—",
                    ping: computer.bestPing,
                    price: DS.priceText(computer.displayPrice, prefix: "")
                ) {
                    confirmOrStart(computer)
                }
            }
        }
    }

    private func tags(for computer: FogplayComputer) -> [Tag] {
        var result: [Tag] = []
        if computer.needSteamAccount {
            result.append(Tag("Steam", symbol: "gamecontroller", tint: DS.accent))
        }
        if computer.supportsSaves(gameId: game.id) {
            result.append(Tag("Сейвы в облаке МТС", symbol: "icloud.and.arrow.up", tint: DS.positive))
        }
        return result
    }

    // MARK: - Занятые компьютеры

    @ViewBuilder
    private var activeSessions: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing) {
            SectionHeader("Занятые компьютеры",
                          subtitle: "Активные сессии — освободив компьютер, вы завершите сессию")

            ForEach(controller.activeSessions) { session in
                HStack(spacing: DS.gridSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.computerName ?? "Компьютер")
                            .font(DS.cardTitle)
                        Text("сессия \(session.hash.prefix(10))…")
                            .font(DS.secondary)
                            .foregroundStyle(DS.textSecondary)
                            .monospacedDigit()
                    }
                    Spacer()
                    ActionButton("Освободить", symbol: "xmark.circle.fill", style: .destructive) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                }
                .padding(DS.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    DS.cardBackground,
                    in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                )
                .focusable(true)
            }
        }
    }

    // MARK: - Старт игры

    private func confirmOrStart(_ computer: FogplayComputer) {
        if let ping = computer.bestPing, ping > 100 {
            pendingStart = computer
        } else {
            startComputer(computer)
        }
    }

    private func startComputer(_ computer: FogplayComputer) {
        controller.startStream(
            game,
            computer: computer,
            steamAccount: controller.steamFilter == .yes
        )
    }
}