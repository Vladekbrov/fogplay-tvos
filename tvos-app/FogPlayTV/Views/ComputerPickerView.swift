import SwiftUI
import FogPlayCore

/// Экран перед запуском игры — как на сайте: три плитки быстрого выбора
/// (лучшая цена / выбор геймеров / мощный), фильтры, список серверов с
/// пингом и подтверждение брони с предупреждением о пинге выше 100 мс.
///
/// Опора: `tvos-design` (DISTANCE-06 — 60pt безопасная зона, FOCUS-01/02/05,
/// FOCUS-09) и `liquid-glass` (стекло только на функциональных плитках
/// быстрого выбора; списки, описания и бейджи — материалы, не стекло).
struct ComputerPickerView: View {
    @EnvironmentObject private var controller: SessionController

    let game: FogplayGame

    /// Компьютер, выбранный с высоким пингом — ждёт подтверждения.
    @State private var pendingStart: FogplayComputer?
    /// Вкладки экрана, как `TabsView` в Android TV: все серверы / автоподбор.
    @State private var serverTab = ServerTab.auto

    enum ServerTab {
        case all, auto
    }

    var body: some View {
        // Экран пушится в стек вкладки — свою NavigationStack и кнопку
        // «Назад» не держим: назад уводит системная кнопка пульта (REMOTE-02).
        VStack(spacing: 0) {
            tabsHeader
            ScrollView {
                VStack(alignment: .leading, spacing: Design.gridSpacing) {
                    if serverTab == .all {
                        filtersSection
                        descriptionSection
                        computersSection
                    } else {
                        if !controller.activeSessions.isEmpty {
                            activeSessionsSection
                        }
                        autoTiersSection
                        descriptionSection
                    }
                }
                .padding(.horizontal, Design.safeInset)
                .padding(.vertical, 32)
            }
        }
        .navigationTitle("Компьютер для «\(game.name)»")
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

    /// Две вкладки как в Android TV (`TabsView`: «Все серверы» / «Автоподбор»).
    private var tabsHeader: some View {
        HStack(spacing: 4) {
            tabButton("Автоподбор", serverTab == .auto) { serverTab = .auto }
            tabButton("Все серверы", serverTab == .all) { serverTab = .all }
        }
        .padding(.horizontal, Design.safeInset)
        .padding(.vertical, 12)
    }

    private func tabButton(_ title: String, _ selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(AT.sidebarItem)
            .foregroundStyle(selected ? AT.paper : AT.textSecondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                selected ? AT.brand : AT.card,
                in: Capsule()
            )
    }

    private func reload() {
        controller.refreshActiveSessions()
        controller.loadAutoCandidates(gameId: game.id)
        controller.loadComputers(gameId: game.id)
    }

    private func startComputer(_ computer: FogplayComputer) {
        controller.startStream(
            game,
            computer: computer,
            steamAccount: controller.steamFilter == .yes
        )
    }

    /// Пинг выше 100 мс — сначала предупреждение, как на сайте.
    private func confirmOrStart(_ computer: FogplayComputer) {
        if let ping = computer.bestPing, ping > 100 {
            pendingStart = computer
        } else {
            startComputer(computer)
        }
    }

    // MARK: - Три плитки (как на сайте)

    private var autoTiersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(Design.sectionTitle)
                .fontWeight(.semibold)

            // Группировка стекла: на tvOS 26 три плитки морфятся как один
            // слой (стекло не может сэмплировать другое стекло).
            GlassGroup(spacing: Design.gridSpacing) {
                HStack(spacing: Design.gridSpacing) {
                    tierCard(
                        title: "Лучшая цена",
                        subtitle: "Сервер по минимальной цене за час",
                        symbol: "tag.fill",
                        candidate: controller.autoCandidates?.minPrice.first
                    )
                    tierCard(
                        title: "Выбор геймеров",
                        subtitle: "На этом сервере играют чаще",
                        symbol: "person.3.fill",
                        candidate: controller.autoCandidates?.optimum.first
                    )
                    tierCard(
                        title: "Мощный",
                        subtitle: "Лучшие характеристики для всех игр",
                        symbol: "cpu",
                        candidate: controller.autoCandidates?.maxPower.first
                    )
                }
            }
        }
    }

    /// Плитка быстрого выбора — функциональный элемент управления (кнопка
    /// «Начать игру» внутри), поэтому ей можно Liquid Glass. Сама кнопка
    /// стекло получает от системы при фокусе — вручную не добавляем.
    private func tierCard(title: String, subtitle: String, symbol: String,
                          candidate: AutoCandidate?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(Design.sectionTitle)
                .foregroundStyle(.secondary)
            Text(title)
                .font(Design.sectionTitle)
            Text(subtitle)
                .font(Design.secondary)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(height: 34, alignment: .topLeading)

            if let candidate = candidate {
                Text("\(candidate.price ?? "?") ₽/час")
                    .font(Design.cardTitle)
                    .bold()
                Button("Начать игру") {
                    controller.startStream(game, auto: candidate,
                                           steamAccount: controller.steamFilter == .yes)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            } else {
                Text("нет в наличии")
                    .font(Design.secondary)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: Design.cardMinHeight)
        .padding(24)
        .background(AT.card, in: RoundedRectangle(cornerRadius: AT.radiusCard, style: .continuous))
    }

    // MARK: - Занятые компьютеры

    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Занятые компьютеры — активные сессии")
                .font(Design.sectionTitle)
                .fontWeight(.semibold)
            Text("Можно освободить, не начиная новую: завершение сессии вернёт компьютер в список.")
                .font(Design.body)
                .foregroundStyle(.secondary)

            ForEach(controller.activeSessions) { session in
                HStack(spacing: Design.gridSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.computerName ?? "компьютер")
                            .font(Design.body)
                        Text("сессия \(session.hash.prefix(10))…")
                            .font(Design.secondary)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 16)
                    // «Освободить» — функциональная кнопка: стекло даёт
                    // система при фокусе, вручную его не добавляем.
                    Button("Освободить", role: .destructive) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(18)
                .background(AT.card, in: RoundedRectangle(cornerRadius: AT.radiusCard, style: .continuous))
            }
        }
    }

    // MARK: - Фильтры

    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Фильтр сейвов — только если игра их вообще поддерживает (как на сайте).
            if game.savesOnline == "1" {
                filterRow(title: "Поддержка сейвов", selection: controller.savesFilter) { filter in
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

    private func filterRow(title: String,
                           selection: SessionController.ComputerFilter,
                           onPick: @escaping (SessionController.ComputerFilter) -> Void) -> some View {
        HStack(spacing: Design.gridSpacing) {
            Text(title)
                .font(Design.body)
                .frame(width: 280, alignment: .leading)
            ForEach(SessionController.ComputerFilter.allCases, id: \.self) { filter in
                // Выбранное состояние: И смена стиля кнопки, И тонирование
                // (FOCUS-01 — никогда только цвет).
                if selection == filter {
                    Button(filter.label) { onPick(filter) }
                        .buttonStyle(.borderedProminent)
                        .tint(Design.accent)
                } else {
                    Button(filter.label) { onPick(filter) }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - Список серверов

    private var computersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Серверы: \(controller.computers.count)")
                .font(Design.sectionTitle)
                .fontWeight(.semibold)

            ForEach(controller.computers) { computer in
                Button {
                    confirmOrStart(computer)
                } label: {
                    computerRow(computer)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Описание игры — ниже фильтров, как на сайте.
    private var descriptionSection: some View {
        Group {
            if let description = game.description, !description.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Описание")
                        .font(Design.sectionTitle)
                        .fontWeight(.semibold)
                    Text(description)
                        .font(Design.body)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Строка сервера — контент (список), поэтому материал, не стекло.
    private func computerRow(_ computer: FogplayComputer) -> some View {
        HStack(spacing: Design.gridSpacing) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Сервер: \(computer.name)")
                    .font(Design.body)

                HStack(spacing: 12) {
                    if let ping = computer.bestPing {
                        pingBadge(ping)
                    }
                    steamBadge(computer)
                    savesBadge(computer)
                }

                Text("\(computer.cpu ?? "?") · \(computer.gpu ?? "?")")
                    .font(Design.secondary)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 8) {
                Text(priceText(computer))
                    .font(Design.sectionTitle)
                Text("Играть")
                    .font(Design.badge)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Design.accent, in: Capsule())
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AT.card, in: RoundedRectangle(cornerRadius: AT.radiusCard, style: .continuous))
    }

    /// Пинг: цвет + своя иконка + текст (FOCUS-01/ACCESS-01 — состояние
    /// никогда не передаётся одним цветом).
    private func pingBadge(_ ping: Int) -> some View {
        let high = ping > 100
        return Label("\(ping) мс",
                     systemImage: high
                        ? "exclamationmark.circle.fill"
                        : "antenna.radiowaves.left.and.right")
            .font(Design.badge)
            .foregroundStyle(high ? .orange : .green)
            .accessibilityLabel(high ? "Пинг \(ping) мс, высокий" : "Пинг \(ping) мс")
    }

    private func priceText(_ computer: FogplayComputer) -> String {
        guard let price = computer.displayPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "\(text) ₽/час"
    }

    private func savesBadge(_ computer: FogplayComputer) -> some View {
        let supported = computer.supportsSaves(gameId: game.id)
        return Label(
            supported ? "Сейвы: есть" : "Сейвов нет",
            systemImage: supported ? "icloud.fill" : "icloud.slash"
        )
        .font(Design.badge)
        .foregroundStyle(supported ? .green : .secondary)
    }

    private func steamBadge(_ computer: FogplayComputer) -> some View {
        Label(
            computer.needSteamAccount ? "Нужен свой Steam" : "Steam не нужен",
            systemImage: computer.needSteamAccount ? "person.crop.circle.badge.questionmark" : "checkmark.circle"
        )
        .font(Design.badge)
        .foregroundStyle(computer.needSteamAccount ? .orange : .secondary)
    }
}