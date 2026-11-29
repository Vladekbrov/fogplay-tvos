=== FILE: FogPlayTV/Views/MainMenuView.swift ===
import SwiftUI

/// Main shell with tab navigation for the FogPlay app.
/// Features rounded pill tab bar at top, 4 sections, and persistent selection.
struct MainShell: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedIndex: Int = 0
    
    // Persist tab selection to UserDefaults
    private let tabSelectionKey = "SelectedTabIndex"
    
    init() {
        // Initialize from UserDefaults
        _selectedIndex = State(initialValue: UserDefaults.standard.integer(forKey: "SelectedTabIndex"))
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Tab bar at top
                TabBar(selectedIndex: $selectedIndex)
                
                // Content area
                TabView(selection: $selectedIndex) {
                    CatalogScreen()
                        .tag(0)
                    
                    LibraryScreen()
                        .tag(1)
                    
                    ComputersScreen()
                        .tag(2)
                    
                    ProfileScreen()
                        .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: selectedIndex) { newValue in
                UserDefaults.standard.set(newValue, forKey: tabSelectionKey)
            }
        }
        .background {
            AppBackground()
        }
    }
}

/// Tab bar component with rounded pill styling
struct TabBar: View {
    @Binding var selectedIndex: Int
    
    private let tabs = ["Игры", "Я играл", "Компьютеры", "Профиль"]
    
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, title in
                    TabItem(
                        title: title,
                        isSelected: selectedIndex == index
                    )
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: Theme.animationDuration)) {
                            selectedIndex = index
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.safeArea)
            .padding(.vertical, 8)
            .padding(.bottom, 16)
        }
        .scrollDisabled(true)
    }
}

/// Individual tab item with selection state
struct TabItem: View {
    let title: String
    let isSelected: Bool
    
    var body: some View {
        Text(title)
            .font(.title3)
            .foregroundColor(isSelected ? Theme.mtsRed : Theme.textPrimary)
            .padding(.vertical, 8)
            .padding(.horizontal, 24)
            .background(
                Capsule()
                    .fill(isSelected ? Theme.mtsRed.opacity(0.3) : Color.clear)
                    .overlay(
                        Capsule()
                            .stroke(isSelected ? Theme.mtsRed : Color.clear, lineWidth: 2)
                    )
            )
    }
}
=== END ===

=== FILE: FogPlayTV/Views/CatalogScreen.swift ===
import SwiftUI

/// Catalog screen showing available games.
/// Features grid of 6 columns with game cards, loading/error/empty states.
struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedGame: FogplayGame?
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    LoadingView(message: "Загрузка игр...")
                } else if let error = errorMessage {
                    ErrorStateView(message: error) {
                        loadGames()
                    }
                } else if controller.games.isEmpty {
                    EmptyStateView(message: "Игры не найдены", systemImage: "gamecontroller")
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: Theme.padding) {
                            ForEach(controller.games) { game in
                                GameCardView(game: game)
                                    .onTapGesture {
                                        selectedGame = game
                                    }
                            }
                        }
                        .padding(Theme.padding)
                    }
                }
            }
            .navigationTitle("Игры")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .background {
                Color.clear
            }
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            if controller.games.isEmpty {
                loadGames()
            }
        }
    }
    
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Theme.padding), count: 6)
    }
    
    private func loadGames() {
        isLoading = true
        errorMessage = nil
        controller.loadGames()
        // Simulate loading state
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isLoading = false
        }
    }
}

/// Loading state view
struct LoadingView: View {
    let message: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                .scaleEffect(2.0)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
        }
        .padding()
    }
}

/// Error state with retry button
struct ErrorStateView: View {
    let message: String
    let retryAction: () -> Void
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(Theme.mtsRed)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button(action: retryAction) {
                Text("Повторить")
                    .font(.title2)
                    .foregroundColor(Theme.textPrimary)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 32)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                            .fill(Theme.mtsRed)
                    )
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding()
    }
}

/// Empty state view
struct EmptyStateView: View {
    let message: String
    let systemImage: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: systemImage)
                .font(.system(size: 60))
                .foregroundColor(Theme.textSecondary)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding()
    }
}
=== END ===

=== FILE: FogPlayTV/Views/LibraryScreen.swift ===
import SwiftUI

/// Library screen showing user's played games.
/// Features grid of 6 columns with game cards, loading from controller.
struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedGame: FogplayGame?
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    LoadingView(message: controller.libraryStatusText.isEmpty ? "Загрузка библиотеки..." : controller.libraryStatusText)
                } else if let error = errorMessage {
                    ErrorStateView(message: error) {
                        loadLibrary()
                    }
                } else if controller.libraryGames.isEmpty {
                    EmptyStateView(message: "Библиотека пуста", systemImage: "book")
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: Theme.padding) {
                            ForEach(controller.libraryGames) { game in
                                GameCardView(game: game)
                                    .onTapGesture {
                                        selectedGame = game
                                    }
                            }
                        }
                        .padding(Theme.padding)
                    }
                }
            }
            .navigationTitle("Я играл")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .background {
                Color.clear
            }
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            loadLibrary()
        }
    }
    
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Theme.padding), count: 6)
    }
    
    private func loadLibrary() {
        isLoading = true
        errorMessage = nil
        controller.loadLibrary()
        
        // Monitor status text for loading completion
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if controller.libraryStatusText.contains("Загружено") || 
               controller.libraryStatusText.isEmpty {
                isLoading = false
            }
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/GameCardView.swift ===
import SwiftUI

/// Game card view for catalog and library screens.
/// Features 16:9 poster image with badges, multi-line title, and price.
struct GameCardView: View {
    let game: FogplayGame
    
    var body: some View {
        Button(action: {}) {
            VStack(alignment: .leading, spacing: 8) {
                // Poster image with badges overlay
                ZStack(alignment: .topTrailing) {
                    // Main image
                    AsyncImage(url: imageURL) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(height: 120)
                    .clipped()
                    .cornerRadius(Theme.cardCornerRadius)
                    
                    // Badges overlay
                    HStack(spacing: 4) {
                        if game.savesOnline == "1" {
                            BadgeView(systemImage: "cloud.fill", title: "Облако")
                        }
                        if game.gamepad == "1" {
                            BadgeView(systemImage: "gamecontroller", title: "Геймпад")
                        }
                    }
                    .padding(8)
                }
                
                // Game info
                VStack(alignment: .leading, spacing: 4) {
                    // Multi-line title - fixed height to prevent truncation
                    Text(game.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                        .frame(minHeight: 44) // Ensures two lines can display
                    
                    // Price
                    if let price = game.minPrice {
                        Text("от \(String(format: "%.0f", price)) ₽/час")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
            }
            .padding()
        }
        .buttonStyle(.card)
    }
    
    private var imageURL: URL? {
        guard let firstImage = game.images.first else { return nil }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)/\(firstImage)")
    }
}

/// Badge view for game features
struct BadgeView: View {
    let systemImage: String
    let title: String
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.caption2)
            
            Text(title)
                .font(.caption2)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.7))
        )
        .foregroundColor(.white)
    }
}

// MARK: - Preview
struct GameCardView_Previews: PreviewProvider {
    static var previews: some View {
        GameCardView(game: FogplayGame(
            id: 1,
            name: "Пример игры",
            minPrice: 199.0,
            description: "Описание игры",
            images: ["image1.jpg"],
            metacriticScore: 85,
            gamepad: "1",
            savesOnline: "1"
        ))
        .environmentObject(SessionController())
    }
}
=== END ===