import SwiftUI
import FogPlayCore

/// Экран игры — по структуре Android TV-клиента (`GameServersFragment`)
/// и сценарию сайта: «Во вкладке „Все серверы“ или „Автоподбор“ выбери
/// подходящий сервер… нажми зелёную кнопку для подключения».
///
/// Состав: заголовок с рейтингом и описанием, настройка «Свой аккаунт
/// Steam», плитки авто-подбора, фильтры, список серверов с пингом и
/// подтверждением при пинге выше 100 мс.
struct GameScreen: View {
    @EnvironmentObject private var store: SessionStore

    let game: FogplayGame
    @State private var pendingStart: FogplayComputer?
    @State private var showSteamHelp = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                header
                settings
                autoPick
                filters
                servers
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, 32)
            .padding(.bottom, 80)
        }
        .navigationTitle(game.name)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if store.isBusy { ProgressView() }
                Button("Обновить") { Task { await store.loadGameData(gameId: game.id) } }
            }
        }
        .alert("Пинг выше 100 мс", isPresented: pingAlertBinding) {
            Button("Отмена", role: .cancel) { pendingStart = nil }
            Button("Продолжить") { confirmStart() }
        } message: {
            Text(pingAlertMessage)
        }
        .alert("Как играть в Steam?", isPresented: $showSteamHelp) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Для игр, которым нужен Steam, войдите в свой аккаунт Steam на сервере перед запуском. Если своего аккаунта нет — включите «Свой аккаунт Steam», и приложение подберёт сервер, где вход уже выполнен.")
        }
        .task { await store.loadGameData(gameId: game.id) }
    }

    // MARK: - Подтверждение высокого пинга

    /// Привязка алерта: открыт, пока выбран компьютер с высоким пингом.
    private var pingAlertBinding: Binding<Bool> {
        Binding(
            get: { pendingStart != nil },
            set: { if !$0 { pendingStart = nil } }
        )
    }

    private var pingAlertMessage: String {
        "Пинг \(pendingStart?.bestPing ?? 0) мс — управление может быть с задержкой. Рекомендуем серверы с пингом до 100 мс."
    }

    private func confirmStart() {
        if let computer = pendingStart {
            store.startStream(game, computer: computer,
                              steamAccount: store.steamFilter == .yes)
        }
        pendingStart = nil
    }

    // MARK: - Заголовок

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 20) {
                Text(game.name)
                    .font(Theme.screenTitle)
                    .lineLimit(2)
                if let score = game.metacriticScore {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(Theme.accent)
                        Text("\(score)")
                            .font(Theme.secondary)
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
                    Badge(text: "Сейвы в облаке МТС", tint: Theme.positive)
                }
                if game.gamepad == "1" {
                    Badge(text: "Геймпад", tint: Theme.textSecondary)
                }
            }

            if let description = game.description, !description.isEmpty {
                Text(description)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(4)
                    .frame(maxWidth: 900, alignment: .leading)
            }
        }
    }

    // MARK: - Настройки

    private var settings: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Настройки")
            HStack(spacing: 28) {
                Button {
                    let on = store.steamFilter != .yes
                    store.setSteamFilter(on ? .yes : .no)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: store.steamFilter == .yes ? "checkmark.square.fill" : "square")
                            .foregroundStyle(store.steamFilter == .yes ? Theme.accent : Theme.textSecondary)
                        Text("Свой аккаунт Steam")
                            .font(Theme.body)
                    }
                }
                .buttonStyle(.card)
                .accessibilityValue(store.steamFilter == .yes ? "включено" : "выключено")

                Button("Как играть в Steam?") { showSteamHelp = true }
                    .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - Автоподбор

    private var autoPick: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Автоподбор",
                          subtitle: "Приложение само выберет сервер под ваш вариант")

            AutoPickCard(
                title: "Лучшая цена",
                subtitle: "Минимальная цена за час игры",
                symbol: "tag.fill",
                price: price(store.autoCandidates?.minPrice.first)
            ) {
                start(store.autoCandidates?.minPrice.first)
            }
            AutoPickCard(
                title: "Выбор геймеров",
                subtitle: "Оптимальное соотношение цены и мощности",
                symbol: "person.3.fill",
                price: price(store.autoCandidates?.optimum.first)
            ) {
                start(store.autoCandidates?.optimum.first)
            }
            AutoPickCard(
                title: "Мощный",
                subtitle: "Максимальная производительность",
                symbol: "cpu",
                price: price(store.autoCandidates?.maxPower.first)
            ) {
                start(store.autoCandidates?.maxPower.first)
            }
        }
    }

    private func price(_ candidate: AutoCandidate?) -> String? {
        guard let candidate, let value = candidate.price, !value.isEmpty else { return nil }
        return "\(value) ₽/час"
    }

    private func start(_ candidate: AutoCandidate?) {
        guard let candidate else { return }
        store.startStream(game, auto: candidate, steamAccount: store.steamFilter == .yes)
    }

    // MARK: - Фильтры

    private var filters: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Фильтры")
            if game.savesOnline == "1" {
                filterRow(title: "Облачные сейвы", selection: $store.savesFilter) {
                    Task { await store.loadGameData(gameId: game.id) }
                }
            }
            filterRow(title: "Нужен Steam", selection: $store.steamGameFilter) {
                Task { await store.loadGameData(gameId: game.id) }
            }
        }
    }

    private func filterRow(title: String,
                           selection: Binding<SessionStore.ComputerFilter>,
                           onChange: @escaping () -> Void) -> some View {
        HStack(spacing: 20) {
            Text(title)
                .font(Theme.body)
                .frame(width: 300, alignment: .leading)
            HStack(spacing: 12) {
                ForEach(SessionStore.ComputerFilter.allCases, id: \.self) { filter in
                    Group {
                        if selection.wrappedValue == filter {
                            Button(filter.label) {
                                selection.wrappedValue = filter
                                onChange()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                        } else {
                            Button(filter.label) {
                                selection.wrappedValue = filter
                                onChange()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Серверы

    private var servers: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Все серверы: \(store.servers.count)",
                          subtitle: "Пинг показан справа — до 100 мс управление комфортное")

            ForEach(store.servers) { server in
                ServerRow(server: server) {
                    if let ping = server.bestPing, ping > 100 {
                        pendingStart = server
                    } else {
                        store.startStream(game, computer: server,
                                          steamAccount: store.steamFilter == .yes)
                    }
                }
            }
        }
    }
}

/// Плитка авто-подбора — функциональный элемент (нажатие начинает игру).
struct AutoPickCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let price: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: symbol)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 8) {
                    Text(title.uppercased())
                        .font(Theme.cardTitle)
                    Text(subtitle)
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .frame(height: 44, alignment: .topLeading)
                }

                Spacer(minLength: 24)

                if let price {
                    Text(price)
                        .font(Theme.sectionTitle)
                        .bold()
                        .monospacedDigit()
                } else {
                    Text("нет в наличии")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 150)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        }
        .buttonStyle(.card)
        .disabled(price == nil)
        .accessibilityLabel(price == nil ? "\(title), нет в наличии" : "\(title), \(price ?? "")")
    }
}