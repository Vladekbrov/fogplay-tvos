import SwiftUI
import FogPlayCore

/// Экран выбора сервера для игры — как на сайте: три плитки авто-подбора
/// (лучшая цена / выбор геймеров / мощный), фильтры, описание игры, занятые
/// компьютеры и список серверов с пингом и подтверждением при пинге > 100 мс.
///
/// Экран пушится в стек вкладки «Игры» (`NavigationStack` держит вкладка),
/// своей `NavigationStack` и кнопки «Назад» нет: назад уводит системная
/// кнопка «Назад»/Menu на пульте (REMOTE-02).
///
/// Опора: `tvos-design` (DISTANCE-01/03/06, FOCUS-01/02/05, ACCESS-01) и
/// `liquid-glass` — стекло только на функциональных плитках авто-подбора,
/// строки серверов и активных сессий это контент: `DS.cardBackground`.
struct GameServerView: View {
    @EnvironmentObject private var controller: SessionController

    let game: FogplayGame

    /// Сервер с пингом выше 100 мс: старт ждёт подтверждения.
    @State private var pendingStart: FogplayComputer?
    /// Стартовый фокус на экране (FOCUS-06): первый чип фильтра Steam.
    @FocusState private var defaultFocus: Bool?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.gridSpacing) {
                autoPickSection
                filtersSection
                descriptionSection
                // Секцию занятых компьютеров показываем только когда они
                // есть: пустой заголовок на 10-foot экране — лишний шум
                // (DISTANCE-03).
                if !controller.activeSessions.isEmpty {
                    activeSessionsSection
                }
                serversSection
            }
            .padding(.horizontal, DS.safeInset)
            .padding(.vertical, 32)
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
        .onAppear {
            reload()
            defaultFocus = true
        }
    }

    // MARK: - Загрузка и старт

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

    // MARK: - Три плитки авто-подбора

    private var autoPickSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)

            // Группировка стекла: на tvOS 26 три плитки морфятся как один
            // слой (стекло не может сэмплировать другое стекло).
            GlassGroup(spacing: DS.gridSpacing) {
                HStack(spacing: DS.gridSpacing) {
                    autoTile(
                        title: "Лучшая цена",
                        subtitle: "Сервер по минимальной цене за час",
                        symbol: "tag.fill",
                        candidate: controller.autoCandidates?.minPrice.first
                    )
                    autoTile(
                        title: "Выбор геймеров",
                        subtitle: "На этом сервере играют чаще",
                        symbol: "person.3.fill",
                        candidate: controller.autoCandidates?.optimum.first
                    )
                    autoTile(
                        title: "Мощный",
                        subtitle: "Лучшие характеристики для игр",
                        symbol: "cpu",
                        candidate: controller.autoCandidates?.maxPower.first
                    )
                }
            }
        }
    }

    /// Плитка авто-подбора — функциональный элемент управления (внутри
    /// кнопка «Начать игру»), поэтому ей положено Liquid Glass. Сама кнопка
    /// стекло получает от системы при фокусе — вручную его не добавляем.
    private func autoTile(title: String, subtitle: String, symbol: String,
                          candidate: AutoCandidate?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(DS.sectionTitle)
                .foregroundStyle(DS.accent)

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
                .font(DS.body)
            } else {
                Text("нет в наличии")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // FOCUS-05: цель по фокусу не мельче 250×150 pt.
        .frame(minHeight: DS.cardMinHeight)
        .padding(24)
        // Модификатор стекла — последним, после layout (навык `liquid-glass`).
        .glassPanel(cornerRadius: DS.radiusCard)
    }

    private func candidatePrice(_ candidate: AutoCandidate) -> String {
        guard let price = candidate.price, !price.isEmpty else {
            return "цена на сайте"
        }
        return "\(price) ₽/час"
    }

    // MARK: - Фильтры

    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Фильтры")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)

            // Фильтр сейвов — только если игра их вообще поддерживает.
            if game.savesOnline == "1" {
                filterRow(title: "Облачные сейвы", selection: controller.savesFilter) { filter in
                    controller.setSavesFilter(filter)
                    controller.loadComputers(gameId: game.id)
                }
            }
            filterRow(title: "Свой аккаунт Steam", selection: controller.steamFilter) { filter in
                // FOCUS-06: на холодном старте авто-плиток ещё нет — фокус
                // встаёт на первый чип этого ряда (tvOS-доступный паттерн).
                .focused($defaultFocus, equals: true)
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
        HStack(spacing: DS.gridSpacing) {
            Text(title)
                .font(DS.body)
                .frame(width: 320, alignment: .leading)

            ForEach(SessionController.ComputerFilter.allCases, id: \.rawValue) { filter in
                filterChip(filter, selected: selection == filter) {
                    onPick(filter)
                }
            }
        }
    }

    /// Чип фильтра: выбранное состояние — и стиль кнопки (заливка вместо
    /// рамки), и тонирование (FOCUS-01 — никогда только цвет).
    @ViewBuilder
    private func filterChip(_ filter: SessionController.ComputerFilter,
                            selected: Bool,
                            action: @escaping () -> Void) -> some View {
        if selected {
            Button(action: action) { Text(filter.label) }
                .font(DS.body)
                .buttonStyle(.borderedProminent)
                .tint(DS.accent)
                .buttonBorderShape(.capsule)
        } else {
            Button(action: action) { Text(filter.label) }
                .font(DS.body)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        }
    }

    // MARK: - Описание игры

    @ViewBuilder
    private var descriptionSection: some View {
        if let description = game.description, !description.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Описание")
                    .font(DS.sectionTitle)
                    .fontWeight(.semibold)
                Text(description)
                    .font(DS.body)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Занятые компьютеры

    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Занятые компьютеры — активные сессии")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)

            Text("Можно освободить, не начиная новую: завершение сессии вернёт компьютер в список.")
                .font(DS.secondary)
                .foregroundStyle(.secondary)

            ForEach(controller.activeSessions) { session in
                HStack(spacing: DS.gridSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.computerName ?? "компьютер")
                            .font(DS.body)
                        Text("сессия \(session.hash.prefix(10))…")
                            .font(DS.secondary)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 16)

                    // «Освободить» — функциональная кнопка: стекло даёт
                    // система при фокусе, вручную его не добавляем.
                    Button("Освободить", role: .destructive) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                    .buttonStyle(.bordered)
                    .font(DS.body)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Активная сессия — контент (строка списка), не стекло.
                .background(
                    DS.cardBackground,
                    in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                )
            }
        }
    }

    // MARK: - Список серверов

    private var serversSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Серверы: \(controller.computers.count)")
                .font(DS.sectionTitle)
                .fontWeight(.semibold)

            if controller.computers.isEmpty {
                Text(controller.isBusy
                     ? "Загружаем серверы…"
                     : "Серверов не найдено — измените фильтры")
                    .font(DS.body)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(controller.computers) { computer in
                    Button {
                        confirmOrStart(computer)
                    } label: {
                        serverRow(computer)
                    }
                    // Системный стиль карточки tvOS: масштаб и тень при
                    // фокусе (FOCUS-01) без ручных модификаторов.
                    .buttonStyle(.card)
                }
            }
        }
    }

    /// Строка сервера — контент (список), поэтому материал/`DS.cardBackground`,
    /// не Liquid Glass.
    private func serverRow(_ computer: FogplayComputer) -> some View {
        HStack(spacing: DS.gridSpacing) {
            VStack(alignment: .leading, spacing: 10) {
                Text(computer.name)
                    .font(DS.cardTitle)

                HStack(spacing: 12) {
                    if let ping = computer.bestPing {
                        pingBadge(ping)
                    }
                    steamBadge(computer)
                    savesBadge(computer)
                }

                Text("\(computer.cpu ?? "—") · \(computer.gpu ?? "—")")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 8) {
                Text(priceText(computer))
                    .font(DS.sectionTitle)
                    .bold()
                Text("Играть")
                    .font(DS.badge)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DS.accent, in: Capsule())
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            DS.cardBackground,
            in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
        )
    }

    /// Пинг: своя иконка + цвет + текст (FOCUS-01/ACCESS-01 — состояние
    /// никогда не передаётся одним цветом).
    private func pingBadge(_ ping: Int) -> some View {
        let high = ping > 100
        return Label("\(ping) мс",
                     systemImage: high
                        ? "exclamationmark.circle.fill"
                        : "antenna.radiowaves.left.and.right")
            .font(DS.badge)
            .foregroundStyle(high ? DS.warning : DS.positive)
            .accessibilityLabel(high ? "Пинг \(ping) мс, высокий" : "Пинг \(ping) мс")
    }

    private func priceText(_ computer: FogplayComputer) -> String {
        guard let price = computer.displayPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "\(text) ₽/час"
    }

    /// Сейвы: зелёная плашка только когда они есть, иначе второстепенный
    /// цвет — состояние никогда не передаётся одним цветом (FOCUS-01).
    @ViewBuilder
    private func savesBadge(_ computer: FogplayComputer) -> some View {
        if computer.supportsSaves(gameId: game.id) {
            Label("Сейвы: есть", systemImage: "icloud.fill")
                .font(DS.badge)
                .foregroundStyle(DS.positive)
        } else {
            Label("Сейвов нет", systemImage: "icloud.slash")
                .font(DS.badge)
                .foregroundStyle(.secondary)
        }
    }

    /// Steam: предупреждающая плашка, когда на сервере нужен свой
    /// аккаунт (иконка + текст + цвет — FOCUS-01/ACCESS-01).
    @ViewBuilder
    private func steamBadge(_ computer: FogplayComputer) -> some View {
        if computer.needSteamAccount {
            Label("Нужен свой Steam",
                  systemImage: "person.crop.circle.badge.questionmark")
                .font(DS.badge)
                .foregroundStyle(DS.warning)
        } else {
            Label("Steam не нужен", systemImage: "checkmark.circle")
                .font(DS.badge)
                .foregroundStyle(.secondary)
        }
    }
}