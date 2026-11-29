
import SwiftUI

/// The library screen, displaying games that the user has previously played.
struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: Theme.spacing) {
                    ForEach(controller.libraryGames, id: \.id) { game in
                        GameCard(game: game) {
                            selectedGame = game
                        }
                    }
                }
                .padding(Theme.safeAreaMargin)
            }
            .navigationTitle("Я играл")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            controller.loadLibrary()
        }
    }
}
