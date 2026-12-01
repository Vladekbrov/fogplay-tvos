import SwiftUI
import FogPlayCore

/// «Игры» — каталог как на сайте: поиск, жанровые чипы, сортировка,
/// сетка карточек 6 в ряд с обложками и ценой.
struct GamesScreen: View {
    @EnvironmentObject private var store: SessionStore
    @State private var selected: FogplayGame?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.gridSpacing), count: Theme.columns)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    filters
                    if store.visibleGames.isEmpty {
                        ScreenState(kind: store.isBusy ? .loading : .empty("По заданным параметрам ничего не найдено")) {
                            Task { await store.loadGames() }
                        }
                    } else {
                        LazyVGrid(columns: columns, spacing: Theme.gridSpacing) {
                            ForEach(store.visibleGames) { game in
                                GameCard(game: game) { selected = game }
                            }
                        }
                        .padding(.bottom, 140)
                    }
                }
                .padding(.horizontal, Theme.safeInset)
            }
            .navigationTitle("Игры")
            .navigationDestination(item: $selected) { game in
                GameScreen(game: game)
            }
        }
        .task { await store.loadGames() }
    }

    /// Фильтры сайта: жанры + сортировка.
    private var filters: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    GenreChip(title: "Все жанры", isSelected: store.genre == nil) {
                        store.setGenre(nil)
                    }
                    ForEach(SessionStore.Genre.allCases, id: \.self) { genre in
                        GenreChip(title: genre.rawValue, isSelected: store.genre == genre) {
                            store.setGenre(genre)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            HStack(spacing: 12) {
                Text("Сортировать по:")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                ForEach(SessionStore.Sort.allCases, id: \.self) { option in
                    GenreChip(title: option.rawValue, isSelected: store.sort == option) {
                        store.sort = option
                    }
                }
            }
        }
    }
}