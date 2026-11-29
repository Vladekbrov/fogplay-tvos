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
