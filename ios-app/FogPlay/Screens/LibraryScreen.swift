import SwiftUI
import FogPlayCore

/// «Библиотека» — по концепту GigaStudio (`library-screen.tsx`):
/// статистика (часы / игры / достижения), «Продолжить» и список «Мои игры».
struct LibraryScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var openGame: FogplayGame?

    private var played: [FogplayGame] { store.playedGames }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    stats
                    continueSection
                    myGamesSection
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

    // MARK: - Заголовок

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Библиотека")
                .font(Theme.screenTitle)
                .tracking(-0.5)
                .foregroundStyle(.white)
            Text("Ваши игры и прогресс в облаке")
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 60)
        .padding(.bottom, 20)
    }

    // MARK: - Статистика

    private var stats: some View {
        HStack(spacing: 0) {
            stat(symbol: "clock", value: "\(played.count)", label: "игр")
            Divider().background(Theme.separator)
            stat(symbol: "gamecontroller", value: "\(played.count)", label: "в библиотеке")
            Divider().background(Theme.separator)
            stat(symbol: "star", value: "\(played.count)", label: "в облаке")
        }
        .padding(.vertical, 14)
        .background(Theme.fill2, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .padding(.horizontal, Theme.gutter)
    }

    private func stat(symbol: String, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(Theme.tint)
            Text(value)
                .font(Theme.bodyLarge)
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.labelSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Продолжить

    @ViewBuilder
    private var continueSection: some View {
        if !played.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "Продолжить")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(played) { game in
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

    // MARK: - Мои игры

    @ViewBuilder
    private var myGamesSection: some View {
        if !played.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "Мои игры")
                GroupedList {
                    ForEach(Array(played.enumerated()), id: \.element.id) { index, game in
                        Button {
                            openGame = game
                        } label: {
                            HStack(spacing: 12) {
                                cover(game)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.name)
                                        .font(.system(size: 16))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("Готова к запуску")
                                        .font(.system(size: 13))
                                        .foregroundStyle(Theme.labelSecondary)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Theme.labelTertiary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                        if index < played.count - 1 {
                            Divider().background(Theme.separator)
                        }
                    }
                }
            }
            .padding(.top, 32)
        } else if store.games.isEmpty, let error = store.errorText, !error.isEmpty {
            ErrorState(message: error) {
                Task { await store.loadGames() }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 48)
        } else {
            EmptyState(text: "Здесь появятся игры, в которые вы играли", symbol: "books.vertical")
                .padding(.top, 48)
        }
    }

    private func cover(_ game: FogplayGame) -> some View {
        Group {
            if let raw = game.images.first(where: { !$0.isEmpty }),
               let url = URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru")) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.fill2
                }
            } else {
                Theme.fill2
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}