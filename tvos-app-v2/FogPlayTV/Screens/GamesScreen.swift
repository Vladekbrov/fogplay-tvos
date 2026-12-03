import SwiftUI
import FogPlayCore

/// «Игры» — каталог обычной версии (`PhoneGamesFragment` +
/// `fragment_games.xml`): верхняя панель с логотипом, поиск и сетка
/// карточек (`games_list_item`): обложка, цена «от N ₽/час», название.
///
/// Фильтр — как `fragment_games_filter.xml` обычной версии: «Поддержка
/// сейвов» и «Свой аккаунт Steam» (в APK это переключатели + цена «от/до»;
/// на tvOS ценовой диапазон заменён переключателями, их хватает).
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

            // Фильтры каталога обычной версии: сейвы и свой Steam.
            HStack(spacing: 32) {
                filterRow(
                    title: "Поддержка сейвов",
                    selection: Binding(
                        get: { store.savesFilter },
                        set: { store.setSavesFilter($0) }
                    )
                )
                filterRow(
                    title: "Свой аккаунт Steam",
                    selection: Binding(
                        get: { store.steamFilter },
                        set: { store.setSteamFilter($0) }
                    )
                )
            }
        }
    }

    /// Строка фильтра: подпись + сегменты «Все / Да / Нет».
    private func filterRow(title: String, selection: Binding<SessionStore.ComputerFilter>) -> some View {
        HStack(spacing: 16) {
            Text(title)
                .font(Theme.secondary)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 260, alignment: .leading)
            HStack(spacing: 12) {
                ForEach(SessionStore.ComputerFilter.allCases, id: \.self) { filter in
                    // Тернарник в .buttonStyle(...) не компилируется —
                    // ветви через Group.
                    Group {
                        if selection.wrappedValue == filter {
                            Button(filter.label) { selection.wrappedValue = filter }
                                .buttonStyle(.borderedProminent)
                                .tint(Theme.accent)
                        } else {
                            Button(filter.label) { selection.wrappedValue = filter }
                                .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Сетка

    @ViewBuilder
    private var content: some View {
        if games.isEmpty {
            ScreenState(kind: store.isBusy ? .loading : .empty("Ничего не найдено")) {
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