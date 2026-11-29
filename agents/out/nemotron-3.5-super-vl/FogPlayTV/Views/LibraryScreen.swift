import SwiftUI

/// "Я играл" section: user's library with explicit loading / error / empty states.
struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Theme.spacing),
        count: 6
    )

    var body: some View {
        NavigationStack {
            Group {
                if controller.isBusy && controller.libraryGames.isEmpty {
                    ScreenState(kind: .loading, retryAction: nil)
                } else if let error = controller.errorText, !error.isEmpty {
                    ScreenState(kind: .error(message: error), retryAction: { controller.loadLibrary() })
                } else if controller.libraryGames.isEmpty {
                    ScreenState(
                        kind: .empty(
                            title: "Библиотека пуста",
                            message: "Вы ещё не запускали игры на FogPlay."
                        ),
                        retryAction: { controller.loadLibrary() }
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: Theme.spacing) {
                            ForEach(controller.libraryGames) { game in
                                GameCardView(game: game) {
                                    selectedGame = game
                                }
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                }
            }
            .navigationTitle("Я играл")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
            .onAppear { controller.loadLibrary() }
        }
    }
}
