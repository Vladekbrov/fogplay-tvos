=== FILE: FogPlayTV/Views/GameScreen.swift ===
import SwiftUI

/// Game detail screen for selecting server and starting stream.
/// Pushed from catalog/library via NavigationStack.
struct GameScreen: View {
    let game: FogplayGame
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedComputer: FogplayComputer?
    @State private var showHighPingAlert = false
    @State private var showSteamHelpAlert = false
    @State private var showConfirmAlert = false
    @State private var isRefreshing = false
    
    // Track if we've loaded computers for this game
    @State private var hasLoadedComputers = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header section
            headerSection
            
            // Settings section
            settingsSection
            
            // Quick choice cards
            quickChoiceSection
            
            // Filters section
            filtersSection
            
            // Servers list
            serversSection
            
            // Active sessions
            if !controller.activeSessions.isEmpty {
                activeSessionsSection
            }
        }
        .navigationTitle(game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: refresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                }
                .disabled(isRefreshing)
                .accessibilityLabel("Обновить")
            }
        }
        .background {
            AppBackground()
        }
        .onAppear {
            guard !hasLoadedComputers else { return }
            loadComputersAndCandidates()
            hasLoadedComputers = true
        }
        .sheet(isPresented: $showSteamHelpAlert) {
            SteamHelpSheet {
                showSteamHelpAlert = false
            }
        }
        .alert("Вы уверены?", isPresented: $showConfirmAlert) {
            Button("Отмена", role: .cancel) { }
            Button("Освободить", role: .destructive) {
                controller.finishActiveSession(hash: selectedSession?.hash ?? "")
            }
        } message: {
            Text("Сессия будет завершена")
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(game.name)
                .font(.largeTitle)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(2)
            
            // Metacritic badge
            if let score = game.metacriticScore {
                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                    Text("\(score)")
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                }
            }
            
            // Tags
            HStack(spacing: 8) {
                if game.savesOnline == "1" {
                    TagView(systemImage: "cloud.fill", title: "Облако")
                }
                if game.gamepad == "1" {
                    TagView(systemImage: "gamecontroller", title: "Геймпад")
                }
            }
            
            // Description
            if let description = game.description {
                Text(description)
                    .font(.body)
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(4)
            }
        }
        .padding(Theme.padding)
    }
    
    // MARK: - Settings Section
    
    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Свой аккаунт Steam")
                    .font(.title3)
                    .foregroundColor(Theme.textPrimary)
                
                Spacer()
                
                // Switch with icon AND text AND color indication
                Button(action: toggleSteamFilter) {
                    HStack(spacing: 8) {
                        Image(systemName: steamIcon)
                            .foregroundColor(steamTint)
                        Text(steamFilterLabel)
                            .font(.title3)
                            .foregroundColor(steamTint)
                    }
                }
                .buttonStyle(SteamToggleStyle(isOn: controller.steamFilter == .yes))
            }
            
            Button("Как играть в Steam?") {
                showSteamHelpAlert = true
            }
            .buttonStyle(AppButtonStyle(title: ""))
        }
        .padding(.horizontal, Theme.padding)
        .padding(.vertical, 8)
    }
    
    private var steamIcon: String {
        controller.steamFilter == .yes ? "checkmark.circle.fill" : "circle"
    }
    
    private var steamTint: Color {
        controller.steamFilter == .yes ? Theme.mtsRed : Theme.textSecondary
    }
    
    private var steamFilterLabel: String {
        controller.steamFilter == .yes ? "Включено" : "Выключено"
    }
    
    private func toggleSteamFilter() {
        let newFilter: ComputerFilter = controller.steamFilter == .yes ? .no : .yes
        controller.setSteamFilter(newFilter)
        loadComputersAndCandidates()
    }
    
    // MARK: - Quick Choice Section
    
    private var quickChoiceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            if let candidates = controller.autoCandidates {
                HStack(spacing: Theme.padding) {
                    QuickChoiceCard(
                        title: "Лучшая цена",
                        candidate: candidates.minPrice.first,
                        action: startMinPriceStream
                    )
                    
                    QuickChoiceCard(
                        title: "Выбор геймеров",
                        candidate: candidates.optimum.first,
                        action: startOptimumStream
                    )
                    
                    QuickChoiceCard(
                        title: "Мощный",
                        candidate: candidates.maxPower.first,
                        action: startMaxPowerStream
                    )
                }
            } else {
                Text("Нет доступных серверов")
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .padding(Theme.padding)
    }
    
    private func startMinPriceStream() {
        guard let candidate = controller.autoCandidates?.minPrice.first else { return }
        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
    }
    
    private func startOptimumStream() {
        guard let candidate = controller.autoCandidates?.optimum.first else { return }
        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
    }
    
    private func startMaxPowerStream() {
        guard let candidate = controller.autoCandidates?.maxPower.first else { return }
        controller.startStream(game, auto: candidate, steamAccount: controller.steamFilter == .yes)
    }
    
    // MARK: - Filters Section
    
    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if game.savesOnline == "1" {
                Text("Сохранения")
                    .font(.title3)
                    .foregroundColor(Theme.textPrimary)
                
                HStack(spacing: 8) {
                    ForEach(ComputerFilter.allCases, id: \.self) { filter in
                        FilterChip(
                            filter: filter,
                            isSelected: controller.savesFilter == filter
                        ) {
                            controller.setSavesFilter(filter)
                            loadComputersAndCandidates()
                        }
                    }
                }
            }
            
            Text("Steam")
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
            
            HStack(spacing: 8) {
                ForEach(ComputerFilter.allCases, id: \.self) { filter in
                    FilterChip(
                        filter: filter,
                        isSelected: controller.steamGameFilter == filter
                    ) {
                        controller.setSteamGameFilter(filter)
                        loadComputersAndCandidates()
                    }
                }
            }
        }
        .padding(Theme.padding)
    }
    
    // MARK: - Servers Section
    
    @State private var selectedSession: FogplaySession?
    
    private var serversSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Серверы")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            if controller.isBusy {
                LoadingView(message: "Загрузка серверов...")
            } else if let error = controller.errorText {
                ErrorStateView(message: error) {
                    loadComputersAndCandidates()
                }
            } else if controller.computers.isEmpty {
                EmptyStateView(message: "Серверы не найдены", systemImage: "server")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(controller.computers) { computer in
                            ServerRow(
                                computer: computer,
                                session: activeSession(for: computer)
                            ) {
                                handleServerTap(computer)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.padding)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
    
    private func activeSession(for computer: FogplayComputer) -> FogplaySession? {
        return controller.activeSessions.first(where: { $0.hash == "\(computer.id)" })
    }
    
    private func handleServerTap(_ computer: FogplayComputer) {
        // Check for high ping
        if let ping = computer.bestPing, ping > 100 {
            selectedComputer = computer
            showHighPingAlert = true
        } else {
            startStream(computer: computer)
        }
    }
    
    private func startStream(computer: FogplayComputer) {
        controller.startStream(game, computer: computer, steamAccount: controller.steamFilter == .yes)
    }
    
    // MARK: - Active Sessions Section
    
    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Активные сессии")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(controller.activeSessions) { session in
                        ActiveSessionRow(
                            session: session,
                            game: game
                        ) {
                            selectedSession = session
                            showConfirmAlert = true
                        }
                    }
                }
                .padding(.horizontal, Theme.padding)
            }
        }
        .padding(.bottom, Theme.padding)
    }
    
    // MARK: - Helpers
    
    private func loadComputersAndCandidates() {
        controller.loadComputers(gameId: game.id)
        controller.loadAutoCandidates(gameId: game.id)
    }
    
    private func refresh() {
        isRefreshing = true
        loadComputersAndCandidates()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isRefreshing = false
        }
    }
}

// MARK: - Supporting Views

struct TagView: View {
    let systemImage: String
    let title: String
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption)
            Text(title)
                .font(.caption)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.1))
        )
        .foregroundColor(Theme.textPrimary)
    }
}

struct QuickChoiceCard: View {
    let title: String
    let candidate: AutoCandidate?
    let action: () -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
            
            if let candidate = candidate {
                Text(candidate.price ?? "Цена не указана")
                    .font(.title3)
                    .foregroundColor(Theme.mtsRed)
            } else {
                Text("нет в наличии")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .padding(Theme.padding)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
        .opacity(candidate == nil ? 0.5 : 1.0)
        .onTapGesture {
            guard candidate != nil else { return }
            action()
        }
    }
}

struct ActiveSessionRow: View {
    let session: FogplaySession
    let game: FogplayGame
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading) {
                    Text(game.name)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text("Сессия: \(session.hash)")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.red)
            }
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .buttonStyle(ActiveSessionStyle())
    }
}

struct ActiveSessionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

struct SteamHelpSheet: View {
    let dismiss: () -> Void
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Как играть в Steam?")
                        .font(.largeTitle)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text("""
Для игры на Steam требуется:
1. Учетная запись Steam
2. Активированный Steam Guard
3. Игра в библиотеке Steam

При выборе сервера с аккаунтом Steam игра будет запущена на сервере,
привязанном к вашему Steam аккаунту.
""")
                    .font(.body)
                    .foregroundColor(Theme.textPrimary)
                }
                .padding(Theme.padding)
            }
            .background {
                AppBackground()
            }
            .toolbar {
                ToolbarItem(placement: .cancellation) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

struct SteamToggleStyle: ButtonStyle {
    let isOn: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.clear)
            .scaleEffect(configuration.isFocused ? 1.05 : 1.0)
    }
}

struct AppButtonStyle: ButtonStyle {
    let title: String
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .background(Color.clear)
    }
}
=== END ===