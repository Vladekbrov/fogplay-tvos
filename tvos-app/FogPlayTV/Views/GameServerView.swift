import SwiftUI
import FogPlayCore

/// Экран выбора сервера для игры — **отдельный раздел** стека вкладки
/// «Игры» / «Я играл»: открывается пушем по тапу на карточку, назад
/// уводит системная кнопка «Назад»/Menu на пульте (REMOTE-02).
///
/// Содержание — как на сайте: три плитки быстрого выбора (лучшая цена /
/// выбор геймеров / мощный), фильтры, описание игры, занятые компьютеры
/// и список серверов с пингом и подтверждением при пинге > 100 мс.
///
/// Опора: `tvos-design` (DISTANCE-01/03/06, FOCUS-01/02/05, ACCESS-01) и
/// `liquid-glass` — стекло только на функциональных плитках быстрого
/// выбора, строки серверов и сессий это контент: `DS.cardBackground`.
struct GameServerView: View {
    @EnvironmentObject private var controller: SessionController

    let game: FogplayGame

    /// Компьютер с высоким пингом: ждёт подтверждения перед стартом.
    @State private var pendingStart: FogplayComputer?

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.gridSpacing) {
                    autoPickSection
                    filtersSection
                    descriptionSection
                    // Занятые компьютеры показываем только если они есть:
                    // пустая секция на 10-футовом экране — шум (DISTANCE-03).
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
        .onAppear { reload() }
    }

    // MARK: - Загрузка данных экрана

    private func reload() {
        controller.refreshActiveSessions()
        controller.loadAutoCandidates(gameId: game.id)
        controller.loadComputers(gameId: game.id)
    }

    // MARK: - Быстрый выбор

    private var autoPickSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            // Группировка стекла: на tvOS 26 плитки сливаются в одно
            // стекло (края не должны задваиваться между элементами).
            GlassGroup(spacing: DS.gridSpacing) {
                HStack(spacing: DS.gridSpacing) {
                    autoTile(
                        title: "Лучшая цена",
                        subtitle: "Минимальная цена за час игры",
                        symbol: "tag.fill",
                        candidate: controller.autoCandidates?.minPrice.first
                    )
                    autoTile(
                        title: "Выбор геймеров",
                        subtitle: "Оптимальное соотношение цены и мощности",
                        symbol: "person.3.fill",
                        candidate: controller.autoCandidates?.optimum.first
                    )
                    autoTile(
                        title: "Мощный",
                        subtitle: "Максимальная производительность",
                        symbol: "cpu",
                        candidate: controller.autoCandidates?.maxPower.first
                    )
                }
            }
        }
    }

    /// Плитка быстрого выбора — функциональный элемент управления
    /// (нажатие начинает игру), поэтому здесь уместно Liquid Glass.
    /// Стекло идёт последним модификатором, после layout.
    private func autoTile(title: String, subtitle: String, symbol: String,
                          candidate: AutoCandidate?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(DS.sectionTitle)
                .foregroundStyle(DS.brand)

            Text(title)
                .font(DS.sectionTitle)

            Text(subtitle)
                .font(DS.secondary)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(height: 44, alignment: .topLeading)

            if let candidate = candidate {
                Text(candidatePrice(candidate))
                    .font(DS.cardTitle)
                    .bold()
                Button("Начать игру") {
                    controller.startStream(game, auto: candidate,
                                           steamAccount: controller.steamFilter == .yes)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(DS.brand)
                .font(DS.body)
            } else {
                Text("нет в наличии")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // FOCUS-05: цель не меньше 250×150 pt.
        .frame(minHeight: DS.cardMinHeight)
        .padding(24)
        .glassPanel(cornerRadius: DS.radiusCard)
    }

    private func candidatePrice(_ candidate: AutoCandidate) -> String {
        guard let price = candidate.price, !price.isEmpty else {
            return "Цена по тарифу"
        }
        return "\(price) ₽/час"
    }

    // MARK: - Фильтры

    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Фильтры")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(DS.brand)

            // Фильтр сейвов — только у игр, которые правда умеют сейвы.
            if game.savesOnline == "1" {
                filterRow(title: "Облачные сейвы", selection: controller.savesFilter) { filter in
                    controller.setSavesFilter(filter)
                    controller.loadComputers(gameId: game.id)
                }
            }
            filterRow(title: "Свой аккаунт Steam", selection: controller.steamFilter) { filter in
                controller.setSteamFilter(filter)
                controller.loadComputers(gameId: game.id)
                controller.loadAutoCandidates(gameId: game.id)
            }
            filterRow(title: "Нужен Steam", selection: controller.steamGameFilter) { filter in
                controller.setSteamGameFilter(filter)
                controller.loadComputers(gameId: game.id)
            }
        }
    }

    /// Ряд фильтра: подпись + три чипа «Все / Да / Нет».
    /// Выбор передаётся и стилем кнопки, и цветом (FOCUS-01: никогда
    /// только цветом).
    private func filterRow(title: String,
                           selection: SessionController.ComputerFilter,
                           onChange: @escaping (SessionController.ComputerFilter) -> Void) -> some View {
        HStack(spacing: 20) {
            Text(title)
                .font(DS.body)
                .frame(width: 340, alignment: .leading)

            HStack(spacing: 12) {
                ForEach(SessionController.ComputerFilter.allCases, id: \.self) { filter in
                    filterChip(filter, selected: selection == filter) {
                        onChange(filter)
                    }
                }
            }
        }
    }

    /// Чип фильтра: выбранный — плотная кнопка акцентом МТС, остальные —
    /// контурные. Выбор виден и по стилю кнопки, и по цвету (FOCUS-01:
    /// никогда только цветом). Разные стили кнопок нельзя выбрать тернарником
    /// — тип не выводится, поэтому ветви через `Group`.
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

    // MARK: - Описание

    @ViewBuilder
    private var descriptionSection: some View {
        if let description = game.description, !description.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Описание")
                    .font(DS.sectionTitle)
                    .fontWeight(.semibold)
                    .foregroundStyle(DS.brand)
                Text(description)
                    .font(DS.body)
                    .foregroundStyle(.secondary)
            }
        }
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

    /// Строка сервера — контент (материал/подложка), не стекло:
    /// `liquid-glass` — стекло только для функциональных элементов.
    private func serverRow(_ computer: FogplayComputer) -> some View {
        Button {
            confirmOrStart(computer)
        } label: {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(computer.name)
                            .font(DS.cardTitle)
                        if computer.supportsSaves(gameId: game.id) {
                            savesBadge
                        }
                        if computer.needSteamAccount {
                            steamBadge
                        }
                    }
                    Text([computer.cpu, computer.gpu].compactMap { $0 }.joined(separator: " · "))
                        .font(DS.secondary)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                pingBadge(computer.bestPing)
                Text(priceText(computer))
                    .font(DS.cardTitle)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                DS.cardBackground,
                in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
            )
        }
        .buttonStyle(.card)
        .accessibilityLabel("\(computer.name), пинг \(computer.bestPing.map { "\($0) мс" } ?? "неизвестен")")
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

    /// Пинг: своя иконка + цвет + метка для VoiceOver (FOCUS-01/ACCESS-01).
    private func pingBadge(_ ping: Int?) -> some View {
        HStack(spacing: 6) {
            Image(systemName: (ping ?? 0) > 100 ? "exclamationmark.circle.fill" : "antenna.radiowaves.left.and.right")
            Text(ping.map { "\($0) мс" } ?? "—")
                .monospacedDigit()
        }
        .font(DS.secondary)
        .foregroundStyle((ping ?? 0) > 100 ? DS.warning : DS.positive)
        .accessibilityLabel("Пинг \(ping ?? 0) мс\((ping ?? 0) > 100 ? ", высокий" : "")")
    }

    private var savesBadge: some View {
        Text("сейвы")
            .font(DS.badge)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private var steamBadge: some View {
        Text("Steam")
            .font(DS.badge)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.ultraThinMaterial, in: Capsule())
    }

    /// Цена сервера: со скидкой, если она есть.
    private func priceText(_ computer: FogplayComputer) -> String {
        guard let price = computer.displayPrice else { return "Цена по тарифу" }
        let amount = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "\(amount) ₽/час"
    }
}