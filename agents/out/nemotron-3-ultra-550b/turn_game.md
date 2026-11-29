=== FILE: FogPlayTV/Views/GameScreen.swift ===
import SwiftUI

/// Game detail screen — pushed from Catalog/Library NavigationStack.
/// Shows game info, auto-pick cards, filters, server list, and active sessions.
public struct GameScreen: View {
    let game: FogplayGame
    @EnvironmentObject private var controller: SessionController

    @State private var showSteamHelp = false
    @State private var showHighPingConfirm = false
    @State private var pendingComputer: FogplayComputer?
    @State private var pendingSteamAccount = false
    @State private var hasLoaded = false

    public init(game: FogplayGame) {
        self.game = game
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                // Header
                headerSection

                // Steam account switch + help
                steamSection

                // Quick auto-pick cards
                if let auto = controller.autoCandidates {
                    autoPickSection(auto)
                }

                // Filters
                filtersSection

                // Server list
                serverListSection

                // Active sessions
                if !controller.activeSessions.isEmpty {
                    activeSessionsSection
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationTitle(game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    reloadAll()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .background { AppBackground() }
        .onAppear {
            if !hasLoaded {
                reloadAll()
                hasLoaded = true
            }
        }
        .alert("Как играть в Steam?", isPresented: $showSteamHelp) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("""
            Включите «Свой аккаунт Steam», чтобы играть в игры из своей библиотеки Steam на удалённом компьютере.

            1. Выберите сервер с надписью «Свой Steam».
            2. При запуске откроется окно входа в Steam.
            3. Войдите в свой аккаунт — игра запустится из вашей библиотеки.
            4. После завершения сессии выйдите из Steam на сервере.

            Важно: пароль не сохраняется и не передаётся разработчикам.
            """)
        }
        .alert("Высокий пинг", isPresented: $showHighPingConfirm) {
            Button("Отмена", role: .cancel) { }
            Button("Всё равно запустить") {
                if let computer = pendingComputer {
                    controller.startStream(game, computer: computer, steamAccount: pendingSteamAccount)
                }
                pendingComputer = nil
            }
        } message: {
            Text("Пинг до сервера \(pendingComputer?.bestPing.map { "\($0) мс" } ?? "неизвестен"). Игра может лагать. Запустить всё равно?")
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Name + Metacritic
            HStack(alignment: .top, spacing: Theme.Spacing.md) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(game.name)
                        .font(Theme.Font.largeTitle)
                        .foregroundStyle(Theme.Color.contentPrimary)
                        .lineLimit(2)

                    if let desc = game.description, !desc.isEmpty {
                        Text(desc)
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Color.contentSecondary)
                            .lineLimit(4)
                    }
                }

                Spacer()

                if let score = game.metacriticScore {
                    MetacriticBadge(score: score)
                }
            }

            // Tags row
            HStack(spacing: Theme.Spacing.sm) {
                if game.savesOnline == "1" {
                    Tag(.cloudSave)
                }
                if game.gamepad == "1" {
                    Tag(.gamepad)
                }
                if let price = game.minPrice {
                    Tag(.price(price))
                }
            }
        }
    }

    // MARK: - Steam Section
    private var steamSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Настройки запуска")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)

            HStack(spacing: Theme.Spacing.lg) {
                // Steam switch implemented as segmented picker for tvOS focus
                SegmentedFilterPicker(
                    selection: Binding(
                        get: { controller.steamFilter },
                        set: { newValue in
                            controller.setSteamFilter(newValue)
                            controller.loadComputers(gameId: game.id)
                            controller.loadAutoCandidates(gameId: game.id)
                        }
                    ),
                    options: ComputerFilter.allCases.map { ($0, $0.label) }
                )

                Button("Как играть в Steam?", systemImage: "questionmark.circle") {
                    showSteamHelp = true
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
            }
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }

    // MARK: - Auto Pick Section
    private func autoPickSection(_ auto: AutoCandidates) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Быстрый выбор")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)

            VStack(spacing: Theme.Spacing.md) {
                AutoPickCard(
                    tier: .minPrice,
                    candidates: auto.minPrice,
                    game: game,
                    steamAccount: controller.steamFilter == .yes,
                    onPick: { candidate in
                        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
                    }
                )

                AutoPickCard(
                    tier: .optimum,
                    candidates: auto.optimum,
                    game: game,
                    steamAccount: controller.steamFilter == .yes,
                    onPick: { candidate in
                        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
                    }
                )

                AutoPickCard(
                    tier: .maxPower,
                    candidates: auto.maxPower,
                    game: game,
                    steamAccount: controller.steamFilter == .yes,
                    onPick: { candidate in
                        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
                    }
                )
            }
        }
    }

    // MARK: - Filters Section
    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Фильтры серверов")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)

            VStack(spacing: Theme.Spacing.md) {
                // Saves filter (only if game supports cloud saves)
                if game.savesOnline == "1" {
                    FilterRow(
                        title: "Облачные сохранения",
                        selection: Binding(
                            get: { controller.savesFilter },
                            set: { newValue in
                                controller.setSavesFilter(newValue)
                                controller.loadComputers(gameId: game.id)
                            }
                        )
                    )
                }

                // Steam filter
                FilterRow(
                    title: "Требует свой Steam",
                    selection: Binding(
                        get: { controller.steamGameFilter },
                        set: { newValue in
                            controller.setSteamGameFilter(newValue)
                            controller.loadComputers(gameId: game.id)
                        }
                    )
                )
            }
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }

    // MARK: - Server List Section
    private var serverListSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack {
                Text("Доступные серверы")
                    .font(Theme.Font.title3)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Spacer()

                if controller.isBusy {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Theme.Color.brand)
                        .scaleEffect(0.8)
                }
            }

            Group {
                if controller.isBusy && controller.computers.isEmpty {
                    LoadingView("Поиск серверов…")
                        .frame(minHeight: 200)
                } else if let error = controller.errorText, controller.computers.isEmpty {
                    InlineErrorView(error) {
                        controller.loadComputers(gameId: game.id)
                    }
                } else if controller.computers.isEmpty {
                    EmptyView(
                        systemImage: "server.rack",
                        title: "Серверов нет",
                        subtitle: "Попробуйте изменить фильтры или обновить позже.",
                        actionLabel: "Обновить",
                        action: { controller.loadComputers(gameId: game.id) }
                    )
                } else {
                    LazyVStack(spacing: Theme.Spacing.md) {
                        ForEach(controller.computers) { computer in
                            ServerRow(
                                computer,
                                gameId: game.id,
                                isSelected: false,
                                onSelect: {
                                    // Selection handled by startStream directly
                                },
                                onStartStream: { steamAccount in
                                    if let ping = computer.bestPing, ping > 100 && ping != 32767 {
                                        pendingComputer = computer
                                        pendingSteamAccount = steamAccount
                                        showHighPingConfirm = true
                                    } else {
                                        controller.startStream(game, computer: computer, steamAccount: steamAccount)
                                    }
                                }
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Active Sessions Section
    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Активные сессии")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)

            LazyVStack(spacing: Theme.Spacing.md) {
                ForEach(controller.activeSessions) { session in
                    ActiveSessionRow(session) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                }
            }
        }
    }

    // MARK: - Helpers
    private func reloadAll() {
        controller.loadComputers(gameId: game.id)
        controller.loadAutoCandidates(gameId: game.id)
        controller.refreshActiveSessions()
    }
}

// MARK: - Metacritic Badge
private struct MetacriticBadge: View {
    let score: Int

    var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Text("\(score)")
                .font(Theme.Font.title2.monospacedDigit().bold())
                .foregroundStyle(scoreColor)

            Text("Metacritic")
                .font(Theme.Font.caption1)
                .foregroundStyle(Theme.Color.contentTertiary)
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .fill(scoreColor.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .stroke(scoreColor.opacity(0.5), lineWidth: 1)
        )
    }

    private var scoreColor: Color {
        switch score {
        case 75...: return Theme.Color.success
        case 50..<75: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }
}

// MARK: - Filter Row
private struct FilterRow: View {
    let title: String
    @Binding var selection: ComputerFilter

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(title)
                .font(Theme.Font.callout)
                .foregroundStyle(Theme.Color.contentSecondary)

            SegmentedFilterPicker(
                selection: $selection,
                options: ComputerFilter.allCases.map { ($0, $0.label) }
            )
        }
    }
}
=== END ===