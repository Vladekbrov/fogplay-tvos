=== FILE: FogPlayTV/Views/GameScreen.swift ===
import SwiftUI

/// Pushed game detail / server selection screen.
/// Never declares its own NavigationStack — it is pushed by the tab's stack.
struct GameScreen: View {
    let game: FogplayGame
    @EnvironmentObject private var controller: SessionController

    @State private var showSteamAlert = false
    @State private var showPingConfirm = false
    @State private var pendingComputer: FogplayComputer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                headerSection
                settingsSection
                quickChoiceSection
                filtersSection
                serversSection
                activeSessionsSection
            }
            .padding(Theme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                AppBackground()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    controller.loadComputers(gameId: game.id)
                    controller.loadAutoCandidates(gameId: game.id)
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .focusableStyle()
            }
        }
        .alert("Как играть в Steam?", isPresented: $showSteamAlert) {
            Button("ОК", role: .cancel) {}
        } message: {
            Text(
                "Чтобы играть в свои игры из Steam, включите опцию «Свой аккаунт Steam» "
                "и войдите в учётную запись при запуске. Игра стартует на выбранном "
                "компьютере с вашим профилем Steam."
            )
        }
        .alert("Высокий пинг", isPresented: $showPingConfirm) {
            Button("Отмена", role: .cancel) {}
            Button("Играть всё равно", role: .destructive) {
                if let computer = pendingComputer {
                    controller.startStream(
                        game,
                        computer: computer,
                        steamAccount: controller.steamFilter == .yes
                    )
                }
            }
        } message: {
            if let computer = pendingComputer, let ping = computer.bestPing {
                Text(
                    "Пинг до \(computer.name) составляет \(ping) мс. Это может повлиять на комфорт игры. Продолжить?"
                )
            } else {
                Text("Продолжить?")
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            HStack(alignment: .top, spacing: Theme.smallSpacing) {
                Text(game.name)
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)

                if let score = game.metacriticScore {
                    Text("Metacritic \(score)")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.primaryText)
                        .padding(.horizontal, Theme.smallSpacing)
                        .padding(.vertical, Theme.smallSpacing / 2)
                        .background(Theme.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                }
            }

            HStack(spacing: Theme.smallSpacing) {
                if game.savesOnline == "1" {
                    Tag(text: "Облачные сохранения")
                }
                if game.gamepad == "1" {
                    Tag(text: "Геймпад")
                }
            }

            if let description = game.description, !description.isEmpty {
                Text(description)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(4)
            }
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Настройки")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.primaryText)

            steamAccountToggle

            SecondaryButton(action: { showSteamAlert = true }) {
                Label("Как играть в Steam?", systemImage: "questionmark.circle")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
    }

    private var steamAccountToggle: some View {
        Button {
            let next: ComputerFilter = controller.steamFilter == .yes ? .no : .yes
            controller.setSteamFilter(next)
            controller.loadComputers(gameId: game.id)
            controller.loadAutoCandidates(gameId: game.id)
        } label: {
            HStack(spacing: Theme.smallSpacing) {
                Image(systemName: controller.steamFilter == .yes ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(controller.steamFilter == .yes ? Theme.accent : Theme.secondaryText)
                Text("Свой аккаунт Steam")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
            }
            .padding(Theme.spacing)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }

    // MARK: - Quick choice

    private var quickChoiceSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Быстрый выбор")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.primaryText)

            HStack(spacing: Theme.spacing) {
                quickPickCard(
                    category: "Лучшая цена",
                    candidate: controller.autoCandidates?.minPrice.first
                )
                quickPickCard(
                    category: "Выбор геймеров",
                    candidate: controller.autoCandidates?.optimum.first
                )
                quickPickCard(
                    category: "Мощный",
                    candidate: controller.autoCandidates?.maxPower.first
                )
            }
        }
    }

    @ViewBuilder
    private func quickPickCard(category: String, candidate: AutoCandidate?) -> some View {
        Group {
            if let candidate {
                AutoPickCard(category: category, candidate: candidate) {
                    controller.startStream(
                        game,
                        auto: candidate,
                        steamAccount: controller.steamFilter == .yes
                    )
                }
            } else {
                disabledCard(title: category, message: "нет в наличии")
            }
        }
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }

    private func disabledCard(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text(title)
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)
            Text(message)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(Theme.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardSurface.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }

    // MARK: - Filters

    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Фильтры")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.primaryText)

            if game.savesOnline == "1" {
                savesFilterChips
            }

            steamGameFilterChips
        }
    }

    private var savesFilterChips: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
            Text("Сохранения в облаке")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)

            HStack(spacing: Theme.smallSpacing) {
                Chip(title: "Все", isSelected: controller.savesFilter == .any) {
                    controller.setSavesFilter(.any)
                    controller.loadComputers(gameId: game.id)
                }
                Chip(title: "Да", isSelected: controller.savesFilter == .yes) {
                    controller.setSavesFilter(.yes)
                    controller.loadComputers(gameId: game.id)
                }
                Chip(title: "Нет", isSelected: controller.savesFilter == .no) {
                    controller.setSavesFilter(.no)
                    controller.loadComputers(gameId: game.id)
                }
            }
        }
    }

    private var steamGameFilterChips: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
            Text("Игры в Steam")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)

            HStack(spacing: Theme.smallSpacing) {
                Chip(title: "Все", isSelected: controller.steamGameFilter == .any) {
                    controller.setSteamGameFilter(.any)
                    controller.loadComputers(gameId: game.id)
                }
                Chip(title: "Да", isSelected: controller.steamGameFilter == .yes) {
                    controller.setSteamGameFilter(.yes)
                    controller.loadComputers(gameId: game.id)
                }
                Chip(title: "Нет", isSelected: controller.steamGameFilter == .no) {
                    controller.setSteamGameFilter(.no)
                    controller.loadComputers(gameId: game.id)
                }
            }
        }
    }

    // MARK: - Servers

    private var serversSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Серверы")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.primaryText)

            serverListContent
        }
    }

    @ViewBuilder
    private var serverListContent: some View {
        if controller.isBusy && controller.computers.isEmpty {
            ScreenState(kind: .loading, retryAction: nil)
        } else if let error = controller.errorText, !error.isEmpty {
            ScreenState(kind: .error(message: error), retryAction: {
                controller.loadComputers(gameId: game.id)
            })
        } else if controller.computers.isEmpty {
            ScreenState(
                kind: .empty(
                    title: "Серверы не найдены",
                    message: "Попробуйте изменить фильтры или обновить список."
                ),
                retryAction: {
                    controller.loadComputers(gameId: game.id)
                }
            )
        } else {
            LazyVStack(spacing: Theme.smallSpacing) {
                ForEach(controller.computers) { computer in
                    serverRow(computer)
                }
            }
        }
    }

    @ViewBuilder
    private func serverRow(_ computer: FogplayComputer) -> some View {
        Button {
            if let ping = computer.bestPing, ping > 100 {
                pendingComputer = computer
                showPingConfirm = true
            } else {
                controller.startStream(
                    game,
                    computer: computer,
                    steamAccount: controller.steamFilter == .yes
                )
            }
        } label: {
            HStack(spacing: Theme.spacing) {
                VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
                    Text(computer.name)
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)

                    HStack(spacing: Theme.smallSpacing) {
                        if computer.needSteamAccount {
                            Tag(text: "Steam")
                        }
                        if computer.supportsSaves(gameId: game.id) {
                            Tag(text: "Облачные сохранения")
                        }
                    }

                    HStack(spacing: Theme.smallSpacing) {
                        Text(computer.cpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                        Text("·")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.tertiaryText)
                        Text(computer.gpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: Theme.smallSpacing / 2) {
                    pingBadge(computer)

                    if let price = computer.displayPrice {
                        Text("\(price, specifier: "%.0f") ₽/ч")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }

                    Image(systemName: "chevron.right")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .padding(Theme.spacing)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }

    @ViewBuilder
    private func pingBadge(_ computer: FogplayComputer) -> some View {
        if let ping = computer.bestPing, ping != 32767 {
            HStack(spacing: Theme.smallSpacing / 2) {
                Circle()
                    .fill(pingColor(ping))
                    .frame(width: 8, height: 8)
                Text("\(ping) мс")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
            }
        } else {
            Label("Недоступен", systemImage: "exclamationmark.circle")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.error)
        }
    }

    private func pingColor(_ ping: Int) -> Color {
        if ping < 50 { return Theme.success }
        if ping < 100 { return Theme.primaryText }
        return Theme.error
    }

    // MARK: - Active sessions

    private var activeSessionsSection: some View {
        Group {
            if !controller.activeSessions.isEmpty {
                VStack(alignment: .leading, spacing: Theme.smallSpacing) {
                    Text("Активные сессии")
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)

                    LazyVStack(spacing: Theme.smallSpacing) {
                        ForEach(controller.activeSessions) { session in
                            activeSessionRow(session)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func activeSessionRow(_ session: FogplaySession) -> some View {
        HStack {
            Text(session.computerName ?? "Компьютер")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)

            Spacer(minLength: 0)

            DestructiveButton(action: {
                controller.finishActiveSession(hash: session.hash)
            }) {
                Text("Освободить")
                    .font(Theme.bodyFont)
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.spacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }
}
=== END ===