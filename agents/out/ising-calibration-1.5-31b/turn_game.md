```swift
// FogPlayTV/Views/GameScreen.swift

import SwiftUI

/// The screen for selecting a game and starting a stream, pushed from the catalog or library.
struct GameScreen: View {
    let game: FogplayGame
    @EnvironmentObject private var controller: SessionController
    @State private var showSteamHelp = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                // Header
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    Text(game.name)
                        .font(Theme.largeTitle)
                        .foregroundColor(.white)
                    if let metacritic = game.metacriticScore {
                        Text("Metacritic: \(metacritic)")
                            .font(Theme.caption)
                            .foregroundColor(Theme.secondaryText)
                    }
                    HStack {
                        if game.savesOnline == "1" {
                            Image(systemName: "cloud")
                                .padding(5)
                                .background(Circle().fill(Theme.accent))
                                .foregroundColor(.white)
                        }
                        if game.gamepad == "1" {
                            Image(systemName: "gamecontroller")
                                .padding(5)
                                .background(Circle().fill(Theme.accent))
                                .foregroundColor(.white)
                        }
                    }
                    if let description = game.description {
                        Text(description)
                            .font(Theme.body)
                            .foregroundColor(Theme.secondaryText)
                            .lineLimit(4)
                    }
                }
                .padding(.bottom, Theme.spacing)

                // Settings
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    Toggle(isOn: Binding(
                        get: { controller.steamFilter == .yes },
                        set: { value in
                            controller.setSteamFilter(value ? .yes : .no)
                            controller.loadComputers(gameId: game.id)
                            controller.loadAutoCandidates(gameId: game.id)
                        }
                    )) {
                        Text("Свой аккаунт Steam")
                            .font(Theme.body)
                    }
                    .tint(Theme.accent)
                    Button("Как играть в Steam?") {
                        showSteamHelp = true
                    }
                    .font(Theme.caption)
                    .foregroundColor(Theme.secondaryText)
                }
                .padding(.bottom, Theme.spacing)

                // Quick choice
                if let candidates = controller.autoCandidates {
                    HStack(spacing: Theme.spacing) {
                        AutoPickCard(
                            title: "Лучшая цена",
                            candidate: candidates.minPrice.first,
                            action: { startStream(candidates.minPrice.first) }
                        )
                        AutoPickCard(
                            title: "Выбор геймеров",
                            candidate: candidates.optimum.first,
                            action: { startStream(candidates.optimum.first) }
                        )
                        AutoPickCard(
                            title: "Мощный",
                            candidate: candidates.maxPower.first,
                            action: { startStream(candidates.maxPower.first) }
                        )
                    }
                    .padding(.bottom, Theme.spacing)
                }

                // Filters
                HStack(spacing: Theme.spacing) {
                    if game.savesOnline == "1" {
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
                    Chip(title: "Steam", isSelected: controller.steamGameFilter == .yes) {
                        controller.setSteamGameFilter(.yes)
                        controller.loadComputers(gameId: game.id)
                    }
                    Chip(title: "Без Steam", isSelected: controller.steamGameFilter == .no) {
                        controller.setSteamGameFilter(.no)
                        controller.loadComputers(gameId: game.id)
                    }
                }
                .padding(.bottom, Theme.spacing)

                // Servers
                if controller.computers.isEmpty {
                    ScreenState(state: .loading, retryAction: {
                        controller.loadComputers(gameId: game.id)
                    })
                } else {
                    ForEach(controller.computers, id: \.id) { computer in
                        ServerRow(computer: computer) {
                            if computer.bestPing ?? 0 > 100 {
                                // Show confirmation alert for high ping
                                // (Implementation of the alert is omitted for brevity)
                            } else {
                                controller.startStream(game, computer: computer, steamAccount: controller.steamFilter == .yes)
                            }
                        }
                    }
                }

                // Active sessions
                if !controller.activeSessions.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.spacing) {
                        Text("Активные сессии")
                            .font(Theme.body)
                            .foregroundColor(.white)
                        ForEach(controller.activeSessions, id: \.hash) { session in
                            HStack {
                                Text(session.computerName ?? "Неизвестно")
                                    .font(Theme.caption)
                                    .foregroundColor(Theme.secondaryText)
                                Spacer()
                                Button("Освободить") {
                                    controller.finishActiveSession(hash: session.hash)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(.bottom, Theme.spacing)
                }
            }
            .padding(Theme.safeAreaMargin)
        }
        .background { AppBackground() }
        .navigationTitle(game.name)
        .toolbar {
            Button(action: {
                controller.loadComputers(gameId: game.id)
                controller.loadAutoCandidates(gameId: game.id)
            }) {
                Image(systemName: "arrow.clockwise")
            }
        }
        .alert("Как играть в Steam?", isPresented: $showSteamHelp) {
            Text("Чтобы играть в игры Steam, вам нужно войти в свой аккаунт Steam на компьютере, который вы выберете для стриминга. После этого вы сможете запускать любые игры из своей библиотеки Steam.")
        }
    }

    private func startStream(_ candidate: AutoCandidate?) {
        if let candidate = candidate {
            controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
        }
    }
}

struct AutoPickCard: View {
    let title: String
    let candidate: AutoCandidate?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack {
                Text(title)
                    .font(Theme.caption)
                    .foregroundColor(.white)
                if let candidate = candidate {
                    Text("\(candidate.price ?? "N/A") ₽/час")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                } else {
                    Text("нет в наличии")
                        .font(Theme.caption)
                        .foregroundColor(Theme.errorText)
                }
            }
            .frame(width: 100, height: 100)
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(Theme.background)
                    .shadow(radius: 5)
            )
        }
        .disabled(candidate == nil)
    }
}

struct ServerRow: View {
    let computer: FogplayComputer
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    Text(computer.name)
                        .font(Theme.body)
                        .foregroundColor(.white)
                    HStack {
                        if computer.needSteamAccount {
                            Image(systemName: "gamecontroller")
                                .padding(5)
                                .background(Circle().fill(Theme.accent))
                                .foregroundColor(.white)
                        }
                        if computer.supportsSaves(gameId: game.id) {
                            Image(systemName: "cloud")
                                .padding(5)
                                .background(Circle().fill(Theme.accent))
                                .foregroundColor(.white)
                        }
                    }
                    Text("\(computer.cpu ?? "N/A") | \(computer.gpu ?? "N/A")")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: Theme.spacing) {
                    Text("\(computer.bestPing ?? "N/A") мс")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                    Text("\(computer.displayPrice ?? "N/A") ₽/час")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(Theme.background)
                    .shadow(radius: 5)
            )
        }
    }
}
```