import SwiftUI

/// "Игры" section: grid of game cards with explicit loading / error / empty states.
struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Theme.spacing),
        count: 6
    )

    var body: some View {
        NavigationStack {
            Group {
                if controller.isBusy && controller.games.isEmpty {
                    ScreenState(kind: .loading, retryAction: nil)
                } else if let error = controller.errorText, !error.isEmpty {
                    ScreenState(kind: .error(message: error), retryAction: { controller.loadGames() })
                } else if controller.games.isEmpty {
                    ScreenState(
                        kind: .empty(
                            title: "Игр не найдено",
                            message: "Каталог пуст. Попробуйте обновить список позже."
                        ),
                        retryAction: { controller.loadGames() }
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: Theme.spacing) {
                            ForEach(controller.games) { game in
                                GameCardView(game: game) {
                                    selectedGame = game
                                }
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                }
            }
            .navigationTitle("Игры")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
            .onAppear { controller.loadGames() }
        }
    }
}
