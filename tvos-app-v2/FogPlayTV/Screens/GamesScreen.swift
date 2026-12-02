import SwiftUI
import FogPlayCore

/// «Игры» — каталог обычной версии (`PhoneGamesFragment` +
/// `fragment_games.xml`): верхняя панель с логотипом, поиск, жанровые
/// чипы и сетка карточек (`games_list_item`): обложка, цена «от N ₽/час»,
/// название. Экран поиска (`fragment_games_search`) сводится к полю над
/// сеткой — на tvOS отдельная клавиатура не нужна.
struct GamesScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var selected: FogplayGame?
    @State private var query: String = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.gridSpacing), count: Theme.columns)

    private var games: [FogplayGame] {
        let base = store.visibleGames
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter { $0.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    TitleBar(title: "Игры")
                    searchAndFilters
                    content
                }
                .padding(.horizontal, Theme.safeInset)
            }
            .navigationDestination(item: $selected) { game in
                GameServersScreen(game: game)
            }
        }
        .task { await store.loadGames() }
    }

    // MARK: - Поиск и фильтры

    private var searchAndFilters: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Image(systemName: "magnifyingglass")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.hint)
                TextField("Поиск", text: $query)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textPrimary)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(Theme.secondary)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.cardRaised, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color(red: 0x23 / 255, green: 0x27 / 255, blue: 0x28 / 255), lineWidth: 2)
            )
            .frame(width: 640)

            // Жанры — чипы, как фильтры сайта и таксономии в APK.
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
        }
    }

    // MARK: - Сетка

    @ViewBuilder
    private var content: some View {
        if games.isEmpty {
            ScreenState(kind: store.isBusy ? .loading : .empty("По заданным параметрам ничего не найдено")) {
                Task { await store.loadGames() }
            }
        } else {
            LazyVGrid(columns: columns, spacing: Theme.gridSpacing) {
                ForEach(games) { game in
                    GameCard(game: game, isPlayed: store.isPlayed(game)) {
                        selected = game
                    }
                }
            }
            .padding(.bottom, 140)
        }
    }
}

/// Жанровой чип: выбранный — красная заливка (акцент МТС), иначе контур.
/// Тернарник в `.buttonStyle(...)` не компилируется — ветви через Group.
struct GenreChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Group {
            if isSelected {
                Button(action: action) { label }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            } else {
                Button(action: action) { label }
                    .buttonStyle(.bordered)
            }
        }
        .accessibilityLabel(title)
    }

    private var label: some View {
        Text(title)
            .font(Theme.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
    }
}