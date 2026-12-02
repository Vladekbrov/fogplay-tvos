import SwiftUI
import FogPlayCore

/// «Я играл» — вкладка библиотеки обычной версии (`PhoneLibraryFragment`):
/// игры, в которые пользователь уже играл, плюс незавершённые сессии.
///
/// История хранится локально (идентификаторы игр в UserDefaults) — как
/// `SharedPreferences` в Android-версии.
struct LibraryScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var selected: FogplayGame?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.gridSpacing), count: Theme.columns)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    TitleBar(title: "Я играл")

                    if store.playedGames.isEmpty {
                        ScreenState(kind: .empty("Здесь появятся игры, в которые вы играли")) {
                            Task { await store.loadGames() }
                        }
                    } else {
                        LazyVGrid(columns: columns, spacing: Theme.gridSpacing) {
                            ForEach(store.playedGames) { game in
                                GameCard(game: game, isPlayed: true) {
                                    selected = game
                                }
                            }
                        }
                        .padding(.bottom, 140)
                    }
                }
                .padding(.horizontal, Theme.safeInset)
            }
            .navigationDestination(item: $selected) { game in
                GameServersScreen(game: game)
            }
        }
        .task { await store.loadGames() }
    }
}