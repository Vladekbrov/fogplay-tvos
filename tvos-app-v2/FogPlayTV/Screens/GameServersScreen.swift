import SwiftUI
import FogPlayCore

/// Экран выбора сервера — по образцу ОБЫЧНОЙ версии:
/// `PhoneComputersFragment` + `phone_computers_activity.xml`.
///
/// Состав, как в телефонном клиенте:
/// 1. Панель: «Назад» слева, «Обновить» справа;
/// 2. Заголовок «Где играем?» (32sp) + название игры;
/// 3. Вкладки `TabsView` — «Автоподбор сервера» / «Все сервера» — и кнопка
///    «Фильтры»;
/// 4. Сортировка «Сначала с лучшим соединением»;
/// 5. Плитки автоподбора (`card_computer_auto_phone`): иконка сервера,
///    название капсом, описание, цена;
/// 6. Карточки серверов (`computers_list_item`): иконка, название, PING,
///    GPU/CPU, теги, цена.
///
/// Адаптация под tvOS: переключатель «Свой аккаунт Steam» из фильтра
/// каталога (`fragment_games_filter`) вынесен на этот экран — он нужен
/// именно здесь, перед подключением.
struct GameServersScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    let game: FogplayGame
    @State private var tab = 0
    @State private var pendingStart: FogplayComputer?
    @State private var showSteamHelp = false

    private let tabs = ["Автоподбор сервера", "Все сервера"]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                PhoneNavBar(
                    title: "Где играем?",
                    subtitle: game.name,
                    backAction: { dismiss() },
                    refreshAction: { Task { await store.loadGameData(gameId: game.id) } }
                )

                PhoneTabs(tabs: tabs, selected: $tab) {
                    showSteamHelp = true
                }

                HStack(spacing: 12) {
                    Text("Сначала с лучшим соединением")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .focusable(true)
                    Image(systemName: "chevron.down")
                        .font(Theme.badge)
                        .foregroundStyle(Theme.textSecondary)
                }

                if tab == 0 {
                    autoPick
                } else {
                    servers
                }

                steamRow
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, 32)
            .padding(.bottom, 80)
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

    // MARK: - Переключатель Steam (из фильтра каталога обычной версии)

    private var steamOn: Binding<Bool> {
        Binding(
            get: { store.steamFilter == .yes },
            set: { on in store.setSteamFilter(on ? .yes : .no) }
        )
    }

    private var steamRow: some View {
        HStack(spacing: 24) {
            SteamControls(isOn: steamOn) {
                showSteamHelp = true
            }
            Spacer(minLength: 16)
        }
    }

    // MARK: - Автоподбор

    @ViewBuilder
    private var autoPick: some View {
        if store.autoCandidates == nil {
            ScreenState(kind: store.isBusy ? .loading : .empty("Ничего не найдено")) {
                Task { await store.loadGameData(gameId: game.id) }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                AutoPickCard(
                    title: "Лучшая цена",
                    subtitle: "Сервер по минимальной цене за час",
                    symbol: "tag.fill",
                    price: price(store.autoCandidates?.minPrice.first)
                ) {
                    start(store.autoCandidates?.minPrice.first)
                }
                AutoPickCard(
                    title: "Оптимальный",
                    subtitle: "Баланс между ценой и характеристиками",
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
    }

    private func price(_ candidate: AutoCandidate?) -> String? {
        guard let candidate, let value = candidate.price, !value.isEmpty else { return nil }
        return "\(value) ₽/час"
    }

    private func start(_ candidate: AutoCandidate?) {
        guard let candidate else { return }
        store.startStream(game, auto: candidate, steamAccount: steamOn.wrappedValue)
    }

    // MARK: - Все сервера

    @ViewBuilder
    private var servers: some View {
        if store.servers.isEmpty {
            ScreenState(kind: store.isBusy ? .loading : .empty("Ничего не найдено")) {
                Task { await store.loadGameData(gameId: game.id) }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(store.servers) { server in
                    ServerCard(server: server) {
                        if let ping = server.bestPing, ping > 100 {
                            pendingStart = server
                        } else {
                            store.startStream(game, computer: server,
                                              steamAccount: steamOn.wrappedValue)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Подтверждение высокого пинга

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
                              steamAccount: steamOn.wrappedValue)
        }
        pendingStart = nil
    }
}