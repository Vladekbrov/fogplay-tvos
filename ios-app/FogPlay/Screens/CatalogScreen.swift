import SwiftUI
import FogPlayCore

/// «Каталог» — дизайн концепта GigaStudio, функции с сайта fogplay.mts.ru:
/// поиск, жанровые чипы (как на сайте), сортировка «Сначала популярные /
/// Сначала дешёвые» и сетка карточек 3:4.
struct CatalogScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var query = ""
    @State private var openGame: FogplayGame?

    private var games: [FogplayGame] {
        let base = store.visibleGames
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter { game in
            game.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || (game.description ?? "").range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    searchField
                    genreChips
                    sortRow
                    grid
                }
                .padding(.bottom, 120)
            }
            .background(Color.clear)
            .navigationDestination(item: $openGame) { game in
                GameDetailScreen(game: game)
            }
        }
        .task { await store.loadGames() }
    }

    // MARK: - Заголовок и поиск

    private var header: some View {
        Text("Каталог")
            .font(Theme.screenTitle)
            .tracking(-0.5)
            .foregroundStyle(.white)
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 60)
            .padding(.bottom, 16)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(Theme.labelSecondary)
            TextField("Игры", text: $query)
                .font(Theme.bodyLarge)
                .foregroundStyle(.white)
                .tint(Theme.tint)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.fill3, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, Theme.gutter)
    }

    // MARK: - Фильтры сайта: жанры и сортировка

    private var genreChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                GenreChip(title: "Все жанры", isSelected: store.genre == nil) {
                    store.setGenre(nil)
                }
                ForEach(SessionStore.Genre.allCases, id: \.self) { genre in
                    GenreChip(title: genre.rawValue, isSelected: store.genre == genre) {
                        store.setGenre(genre)
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 14)
        }
    }

    private var sortRow: some View {
        HStack(spacing: 8) {
            Text("Сортировать по:")
                .font(Theme.bodyMedium)
                .foregroundStyle(Theme.labelSecondary)
            ForEach(SessionStore.Sort.allCases, id: \.self) { option in
                GenreChip(title: option.rawValue, isSelected: store.sort == option) {
                    store.sort = option
                }
            }
            Spacer(minLength: 8)
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 14)
    }

    // MARK: - Сетка

    @ViewBuilder
    private var grid: some View {
        if store.games.isEmpty && store.isBusy {
            LoadingState()
        } else if store.games.isEmpty, let error = store.errorText, !error.isEmpty {
            ErrorState(message: error) {
                Task { await store.loadGames() }
            }
            .padding(.horizontal, Theme.gutter)
        } else if games.isEmpty {
            EmptyState(text: "Ничего не нашлось", symbol: "magnifyingglass")
                .padding(.horizontal, Theme.gutter)
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(games) { game in
                    GameCard(game: game) {
                        openGame = game
                    }
                    .aspectRatio(3.0 / 4.0, contentMode: .fit)
                }
            }
            .padding(.horizontal, Theme.gutter)
        }
    }
}

/// Жанровой чип: выбранный — заливка tint, иной — fills-3.
struct GenreChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? .white : Color.white.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Theme.tint : Theme.fill3, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}