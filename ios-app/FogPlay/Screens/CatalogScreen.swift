import SwiftUI
import FogPlayCore

/// «Каталог» — по концепту GigaStudio (`catalog-screen.tsx`): заголовок,
/// поиск, чики категорий и сетка карточек 2 колонки (aspect 3/4).
struct CatalogScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var query = ""
    @State private var category = "Все"
    @State private var openGame: FogplayGame?

    /// Категории концепта; «Все» + набор жанров из store.
    private let categories = ["Все", "Экшен", "RPG", "Шутер", "Гонки", "Спорт",
                              "Файтинг", "Выживание", "Песочница"]

    private var games: [FogplayGame] {
        let base = store.visibleGames
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return base.filter { game in
            let inCategory = category == "Все"
                || game.name.range(of: category, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || (game.description ?? "").range(of: category, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            let inQuery = q.isEmpty
                || game.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            return inCategory && inQuery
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
                    categoryChips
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

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { item in
                    CategoryChip(title: item, isSelected: category == item) {
                        category = item
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 14)
        }
    }

    // MARK: - Сетка

    @ViewBuilder
    private var grid: some View {
        if store.games.isEmpty && store.isBusy {
            LoadingState()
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