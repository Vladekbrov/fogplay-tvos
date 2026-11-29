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
