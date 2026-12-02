import SwiftUI
import FogPlayCore

/// Экран выбора сервера для игры — по образцу обычной версии:
/// `PhoneComputersFragment` (`fragment_servers.xml`) и TV-режим этого же
/// фрагмента (`fragment_game_servers.xml` + `game_servers_item__*`).
///
/// Состав, как в APK:
/// 1. Заголовок с названием игры и логотипом (fragment_title_view);
/// 2. «Автоподбор сервера» — горизонтальный ряд плиток: Лучшая цена /
///    Выбор геймеров / Мощный (game_servers_item__autoservers_card);
/// 3. Переключатель «Свой аккаунт Steam» + «Как играть в Steam?»
///    (game_servers_item__controls);
/// 4. «Все сервера» — карточки серверов: название капсом, теги, PING,
///    GPU/CPU, цена (game_servers_item__server);
/// 5. Подтверждение при пинге выше 100 мс.
struct GameServersScreen: View {
    @EnvironmentObject private var store: SessionStore

    let game: FogplayGame
    @State private var pendingStart: FogplayComputer?
    @State private var showSteamHelp = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                TitleBar(title: game.name)

                SectionHeader(
                    title: "Автоподбор сервера",
                    subtitle: "Приложение само выберет сервер под ваш вариант"
                )
                autoPick

                SectionHeader(title: "Настройки")
                // Проекция $steamOn невозможна для вычисляемого свойства —
                // передаём само значение Binding.
                SteamControls(isOn: steamOn) {
                    showSteamHelp = true
                }

                SectionHeader(
                    title: "Все сервера: \(store.servers.count)",
                    subtitle: "PING показан справа — до 100 мс управление комфортное"
                )
                servers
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

    // MARK: - Переключатель Steam

    private var steamOn: Binding<Bool> {
        Binding(
            get: { store.steamFilter == .yes },
            set: { on in store.setSteamFilter(on ? .yes : .no) }
        )
    }

    // MARK: - Автоподбор

    private var autoPick: some View {
        VStack(alignment: .leading, spacing: 16) {
            AutoPickCard(
                title: "Лучшая цена",
                subtitle: "Сервер по минимальной цене за час",
                symbol: "tag.fill",
                price: price(store.autoCandidates?.minPrice.first)
            ) {
                start(store.autoCandidates?.minPrice.first)
            }
            AutoPickCard(
                title: "Выбор геймеров",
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
            ScreenState(kind: store.isBusy ? .loading : .empty("Серверы не найдены")) {
                Task { await store.loadGameData(gameId: game.id) }
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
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