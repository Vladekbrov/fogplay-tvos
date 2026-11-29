import SwiftUI
import FogPlayCore

/// Экран выбора сервера для игры — **отдельный раздел** стека вкладки
/// «Игры» / «Я играл»: открывается пушем по тапу на карточку, назад
/// уводит системная кнопка «Назад»/Menu на пульте (REMOTE-02).
///
/// Структура взята с сайта и Android TV-версии клиента
/// (`game_servers_item__*` в APK): заголовок с рейтингом и описанием,
/// переключатель «Свой аккаунт Steam» и справка по Steam, карточки
/// быстрого выбора во всю ширину, список серверов строками с тегами,
/// CPU/GPU, пингом и ценой.
///
/// Опора: `tvos-design` (DISTANCE-01/03/06, FOCUS-01/02/05, ACCESS-01) и
/// `liquid-glass` — стекло только на функциональных карточках быстрого
/// выбора, строки серверов это контент: `DS.cardBackground`.
struct GameServerView: View {
    @EnvironmentObject private var controller: SessionController

    let game: FogplayGame

    /// Компьютер с высоким пингом: ждёт подтверждения перед стартом.
    @State private var pendingStart: FogplayComputer?
    /// Показ справки «Как играть в Steam?».
    @State private var showSteamHelp = false

    var body: some View {
        // ВАЖНО: `.frame(maxWidth: .infinity, maxHeight: .infinity)` — на
        // ScrollView внутри ZStack. Без него ZStack центрирует содержимое,
        // и верх экрана (заголовок, быстрый выбор) уезжает за край.
        ZStack {
            AppBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.gridSpacing) {
                    headerSection
                    controlsSection
                    filtersSection
                    autoPickSection
                    // Занятые компьютеры — только если они есть: пустая
                    // секция на 10-футовом экране это шум (DISTANCE-03).
                    if !controller.activeSessions.isEmpty {
                        activeSessionsSection
                    }
                    serversSection
                }
                .padding(.horizontal, DS.safeInset)
                .padding(.vertical, 32)
                // Нижний запас: последняя секция не срезана краем экрана.
                .padding(.bottom, 80)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
                if let computer = pendingStart {
                    startComputer(computer)
                }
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

    /// Как на сайте: название, рейтинг (Metacritic) значком, чем игра
    /// управляется и облачные сейвы, затем описание.
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 20) {
                Text(game.name)
                    .font(DS.screenTitle)
                    .lineLimit(2)

                if let score = game.metacriticScore {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(DS.brand)
                        Text("\(score)")
                            .font(DS.secondary)
                            .bold()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityLabel("Рейтинг \(score)")
                }
            }

            HStack(spacing: 10) {
                if game.savesOnline == "1" {
                    tag("Сейвы в облаке МТС", tint: DS.positive)
                }
                if game.gamepad == "1" {
                    tag("Геймпад", tint: .secondary)
                }
            }

            if let description = game.description, !description.isEmpty {
                Text(description)
                    .font(DS.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .frame(maxWidth: 900, alignment: .leading)
            }
        }
    }

    // MARK: - Настройки

    /// Как на сайте: переключатель «Свой аккаунт Steam» и справка по Steam.
    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Настройки")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            HStack(spacing: 28) {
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
                            .foregroundStyle(controller.steamFilter == .yes ? DS.brand : .secondary)
                        Text("Свой аккаунт Steam")
                            .font(DS.body)
                    }
                }
                .buttonStyle(.card)
                .accessibilityValue(controller.steamFilter == .yes ? "включено" : "выключено")

                Button {
                    showSteamHelp = true
                } label: {
                    Label("Как играть в Steam?", systemImage: "info.circle")
                        .font(DS.secondary)
                }
                .buttonStyle(.card)
            }
        }
    }

    // MARK: - Фильтры серверов

    /// Фильтры — это параметры API компьютеров (`save`, `steamacc`,
    /// `hasStoreAccount`), поэтому они остаются: сайт показывает то же
    /// самое тегами в строках серверов.
    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Фильтры")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            if game.savesOnline == "1" {
                filterRow(title: "Облачные сейвы", selection: controller.savesFilter) { filter in
                    controller.setSavesFilter(filter)
                    controller.loadComputers(gameId: game.id)
                }
            }
            filterRow(title: "Нужен Steam", selection: controller.steamGameFilter) { filter in
                controller.setSteamGameFilter(filter)
                controller.loadComputers(gameId: game.id)
            }
        }
    }

    /// Ряд фильтра: подпись + чипы «Все / Да / Нет». Выбор передаётся и
    /// стилем кнопки, и цветом (FOCUS-01: никогда только цветом). Разные
    /// стили кнопок нельзя выбрать тернарником — тип не выводится, поэтому
    /// ветви через `Group`.
    private func filterRow(title: String,
                           selection: SessionController.ComputerFilter,
                           onChange: @escaping (SessionController.ComputerFilter) -> Void) -> some View {
        HStack(spacing: 20) {
            Text(title)
                .font(DS.body)
                .frame(width: 300, alignment: .leading)

            HStack(spacing: 12) {
                ForEach(SessionController.ComputerFilter.allCases, id: \.self) { filter in
                    filterChip(filter, selected: selection == filter) {
                        onChange(filter)
                    }
                }
            }
        }
    }

    private func filterChip(_ filter: SessionController.ComputerFilter,
                            selected: Bool,
                            action: @escaping () -> Void) -> some View {
        Group {
            if selected {
                Button(action: action) {
                    Text(filter.label)
                        .font(DS.secondary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(DS.brand)
            } else {
                Button(action: action) {
                    Text(filter.label)
                        .font(DS.secondary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - Быстрый выбор

    /// Три карточки авто-подбора во всю ширину — как на сайте: значок,
    /// заголовок, описание, цена и кнопка старта.
    private var autoPickSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            // Группировка стекла: на tvOS 26 карточки сливаются в одно
            // стекло, края не задваиваются между элементами.
            GlassGroup(spacing: DS.gridSpacing) {
                VStack(spacing: DS.gridSpacing) {
                    autoCard(
                        title: "Лучшая цена",
                        description: "Минимальная цена за час игры",
                        symbol: "tag.fill",
                        candidate: controller.autoCandidates?.minPrice.first
                    )
                    autoCard(
                        title: "Выбор геймеров",
                        description: "Оптимальное соотношение цены и мощности",
                        symbol: "person.3.fill",
                        candidate: controller.autoCandidates?.optimum.first
                    )
                    autoCard(
                        title: "Мощный",
                        description: "Максимальная производительность",
                        symbol: "cpu",
                        candidate: controller.autoCandidates?.maxPower.first
                    )
                }
            }
        }
    }

    /// Карточка быстрого выбора — функциональный элемент управления
    /// (нажатие начинает игру), поэтому здесь уместно Liquid Glass.
    /// Стекло идёт последним модификатором, после layout.
    private func autoCard(title: String, description: String, symbol: String,
                          candidate: AutoCandidate?) -> some View {
        HStack(spacing: 24) {
            Image(systemName: symbol)
                .font(DS.sectionTitle)
                .foregroundStyle(DS.brand)
                .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 8) {
                Text(title.uppercased())
                    .font(DS.cardTitle)
                Text(description)
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 24)

            if let candidate = candidate {
                VStack(alignment: .trailing, spacing: 10) {
                    Text(candidatePrice(candidate))
                        .font(DS.sectionTitle)
                        .bold()
                    Button("Начать игру") {
                        controller.startStream(game, auto: candidate,
                                               steamAccount: controller.steamFilter == .yes)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(DS.brand)
                    .font(DS.body)
                }
            } else {
                Text("нет в наличии")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        // FOCUS-05: цель не меньше 250×150 pt.
        .frame(minHeight: DS.cardMinHeight)
        .glassPanel(cornerRadius: DS.radiusCard)
    }

    private func candidatePrice(_ candidate: AutoCandidate) -> String {
        guard let price = candidate.price, !price.isEmpty else {
            return "Цена по тарифу"
        }
        return "\(price) ₽/час"
    }

    // MARK: - Занятые компьютеры

    @ViewBuilder
    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Занятые компьютеры — активные сессии")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            ForEach(controller.activeSessions) { session in
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.computerName ?? "Компьютер")
                            .font(DS.cardTitle)
                        Text("сессия \(session.hash.prefix(10))…")
                            .font(DS.secondary)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer()
                    Button("Освободить", role: .destructive) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    DS.cardBackground,
                    in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                )
            }
        }
    }

    // MARK: - Серверы

    private var serversSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Серверы: \(controller.computers.count)")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            ForEach(controller.computers) { computer in
                serverRow(computer)
            }
        }
    }

    /// Строка сервера во всю ширину — как на сайте: слева имя, теги и
    /// CPU/GPU, справа пинг и цена. Строка — контент (материал/подложка),
    /// не стекло: `liquid-glass` — стекло только для функциональных
    /// элементов.
    private func serverRow(_ computer: FogplayComputer) -> some View {
        Button {
            confirmOrStart(computer)
        } label: {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(computer.name.uppercased())
                        .font(DS.cardTitle)

                    HStack(spacing: 8) {
                        if computer.needSteamAccount {
                            tag("Steam", tint: DS.accent)
                        }
                        if computer.supportsSaves(gameId: game.id) {
                            tag("Сейвы в облаке МТС", tint: DS.positive)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        specRow("CPU", computer.cpu ?? "—")
                        specRow("GPU", computer.gpu ?? "—")
                    }
                }

                Spacer(minLength: 28)

                VStack(alignment: .trailing, spacing: 14) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ПИНГ")
                            .font(DS.badge)
                            .foregroundStyle(.secondary)
                        Text(computer.bestPing.map { "\($0) мс" } ?? "—")
                            .font(DS.sectionTitle)
                            .bold()
                            .monospacedDigit()
                            .foregroundStyle((computer.bestPing ?? 0) > 100 ? DS.warning : DS.positive)
                    }
                    Text(priceText(computer))
                        .font(DS.sectionTitle)
                        .bold()
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                DS.cardBackground,
                in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
            )
        }
        .buttonStyle(.card)
        .accessibilityLabel("\(computer.name), пинг \(computer.bestPing.map { "\($0) мс" } ?? "неизвестен")")
    }

    /// Строка характеристики: серая подпись + значение.
    private func specRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(DS.secondary)
                .foregroundStyle(.secondary)
            Text(value)
                .font(DS.secondary)
                .lineLimit(1)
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

    // MARK: - Значки и подписи

    /// Плашка-тег (как `taxonomies` на сайте).
    private func tag(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(DS.badge)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint.opacity(0.25), in: Capsule())
            .foregroundStyle(.white)
    }

    /// Цена сервера: со скидкой, если она есть.
    private func priceText(_ computer: FogplayComputer) -> String {
        guard let price = computer.displayPrice else { return "Цена по тарифу" }
        let amount = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "\(amount) ₽/час"
    }
}