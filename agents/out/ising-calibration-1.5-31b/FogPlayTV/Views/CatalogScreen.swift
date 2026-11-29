
import SwiftUI

/// The catalog screen, displaying a grid of games that can be streamed.
struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: Theme.spacing) {
                    ForEach(controller.games, id: \.id) { game in
                        GameCard(game: game) {
                            selectedGame = game
                        }
                    }
                }
                .padding(Theme.safeAreaMargin)
            }
            .navigationTitle("Игры")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            controller.loadGames()
        }
    }
}
