import SwiftUI
import FogPlayCore

/// «Главная» — по концепту GigaStudio (`home-screen.tsx`):
/// шапка с названием и колокольчиком, баннер «Играй без загрузок»,
/// плашка «Первый час бесплатно», горизонтальные секции «Продолжить»,
/// «Новинки» и «Популярное».
struct HomeScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var openGame: FogplayGame?
    @State private var showCatalog = false

    /// Минимальная цена по каталогу — для плашки «Первый час бесплатно».
    private var minPrice: Double {
        store.games.compactMap(\.minPrice).min() ?? 35
    }

    /// «Продолжить» — игры, в которые уже играли (история на устройстве).
    private var continueGames: [FogplayGame] {
        Array(store.playedGames.prefix(6))
    }

    /// «Новинки» — хвост каталога (API отдаёт популярные первыми).
    private var newGames: [FogplayGame] {
        Array(store.games.suffix(6).reversed())
    }

    /// «Популярное» — начало каталога.
    private var popularGames: [FogplayGame] {
        Array(store.games.prefix(6))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    banner
                    promoCard
                    errorState
                    continueSection
                    serversSection
                    newSection
                    popularSection
                }
                .padding(.bottom, 120)
            }
            .background(Color.clear)
            .navigationDestination(item: $openGame) { game in
                GameDetailScreen(game: game)
            }
            .navigationDestination(isPresented: $showCatalog) {
                CatalogScreen()
            }
        }
        .task { await store.loadGames() }
        .task { await store.loadServers() }
    }

    // MARK: - Шапка

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            Text("FogPlay")
                .font(Theme.screenTitle)
                .tracking(-0.5)
                .foregroundStyle(.white)

            Spacer(minLength: 12)

            Button {} label: {
                Image(systemName: "bell")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Theme.tint)
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(Theme.iosRed)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Color.black, lineWidth: 2))
                            .offset(x: 2, y: -2)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Уведомления")
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 60)
        .padding(.bottom, 20)
    }

    // MARK: - Баннер

    private var banner: some View {
        ZStack(alignment: .bottomLeading) {
            // Обложка баннера: первая игра каталога как «медиа» фона.
            bannerCover

            LinearGradient(
                colors: [Color.black.opacity(0.85), Color.black.opacity(0.20), .clear],
                startPoint: .bottom,
                endPoint: .top
            )

            VStack(alignment: .leading, spacing: 4) {
                Text("Играй без загрузок")
                    .font(Theme.bodyMedium)
                    .foregroundStyle(Color.white.opacity(0.75))
                Text("100+ игр прямо в облаке")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)

                NavigationLink {
                    CatalogScreen()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Смотреть каталог")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .prominentTint(Theme.tint)
                .padding(.top, 6)
            }
            .padding(20)
        }
        .frame(height: 192)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusBanner, style: .continuous))
        .padding(.horizontal, Theme.gutter)
    }

    @ViewBuilder
    private var bannerCover: some View {
        if let game = store.games.first, let url = coverURL(game) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Theme.fill2
            }
        } else {
            Theme.fill2
        }
    }

    // MARK: - Плашка «Первый час бесплатно»

    private var promoCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "gift")
                    .font(.system(size: 20))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.20),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Первый час бесплатно")
                        .font(Theme.bodyLarge)
                        .foregroundStyle(.white)
                    Text("Час игры на любом сервере — потом от \(priceText) ₽/час")
                        .font(Theme.bodyMedium)
                        .foregroundStyle(Color.white.opacity(0.75))
                }
            }

            NavigationLink {
                CatalogScreen()
            } label: {
                WhiteButton(title: "Выбрать игру") {}
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Theme.iosIndigo, Theme.tint],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous)
        )
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 24)
    }

    private var priceText: String {
        PriceFormat.perHour(minPrice)
    }

    // MARK: - Секции

    /// Ошибка загрузки каталога — видна пользователю, а не молчаливый
    /// пустой экран.
    @ViewBuilder
    private var errorState: some View {
        if store.games.isEmpty, let error = store.errorText, !error.isEmpty {
            ErrorState(message: error) {
                Task { await store.loadGames() }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 24)
        }
    }

    /// «Все серверы» — функция вкладки сайта: серверы без привязки к игре,
    /// отсортированные по пингу.
    @ViewBuilder
    private var serversSection: some View {
        if !store.servers.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "Все серверы")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.servers.sorted { ($0.bestPing ?? .max) < ($1.bestPing ?? .max) }.prefix(8), id: \.id) { server in
                            NavigationLink {
                                CatalogScreen()
                            } label: {
                                HomeServerCard(server: server)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
            }
            .padding(.top, 32)
        }
    }

    private var continueSection: some View {
        Group {
            if !continueGames.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: "Продолжить", action: "Все") {
                        showCatalog = true
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(continueGames) { game in
                                ContinueCard(game: game, progress: nil) {
                                    openGame = game
                                }
                                .frame(width: 256, height: 160)
                            }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                }
                .padding(.top, 32)
            }
        }
    }

    private var newSection: some View {
        Group {
            if !newGames.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: "Новинки")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(newGames) { game in
                                GameCard(game: game, showsNewBadge: true, badge: nil) {
                                    openGame = game
                                }
                                .frame(width: 144, height: 208)
                            }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                }
                .padding(.top, 32)
            }
        }
    }

    private var popularSection: some View {
        Group {
            if !popularGames.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: "Популярное")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(popularGames) { game in
                                GameCard(game: game, badge: badge(for: game)) {
                                    openGame = game
                                }
                                .frame(width: 144, height: 208)
                            }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                }
                .padding(.top, 32)
            }
        }
    }

    /// Бейдж «Игра года» для лучшего рейтинга в подборке.
    private func badge(for game: FogplayGame) -> String? {
        guard let score = game.metacriticScore else { return nil }
        let top = popularGames.compactMap(\.metacriticScore).max() ?? 0
        return score == top ? "Игра года" : nil
    }

    private func coverURL(_ game: FogplayGame) -> URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }
}