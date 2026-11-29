=== FILE: FogPlayTV/Views/MainMenuView.swift ===
import SwiftUI

/// Main shell: rounded pill tab bar at the top with four sections.
/// The selected tab is remembered in UserDefaults.
/// Background is applied with `.background { AppBackground() }` on the root
/// view — never a ZStack of full-screen layers.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController

    /// Persists the last selected tab in UserDefaults.
    @AppStorage("selectedShellTab") private var selectedTabRaw: Int = Tab.games.rawValue

    private var selectedTab: Tab {
        get { Tab(rawValue: selectedTabRaw) ?? .games }
        set { selectedTabRaw = newValue.rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            TabBar(selected: Binding(
                get: { selectedTab },
                set: { selectedTab = $0 }
            ))

            ScrollView {
                switch selectedTab {
                case .games:
                    CatalogScreen()
                case .library:
                    LibraryScreen()
                case .computers:
                    ComputersScreen()
                case .profile:
                    ProfileScreen()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/CatalogScreen.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/LibraryScreen.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/GameCardView.swift ===
import SwiftUI

/// Game card: 16:9 poster, material badges over the image, two-line title,
/// price "от N ₽/час". Minimum focus target 250×150 pt.
struct GameCardView: View {
    let game: FogplayGame
    let onSelect: () -> Void

    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                makeButton()
                    .buttonStyle(.card)
            } else {
                makeButton()
            }
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }

    @ViewBuilder
    private func makeButton() -> some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: Theme.smallSpacing) {
                ZStack(alignment: .bottomTrailing) {
                    posterImage

                    HStack(spacing: Theme.smallSpacing / 2) {
                        if game.savesOnline == "1" {
                            BadgeCircle(
                                icon: "icloud.and.arrow.down",
                                accessibilityLabel: "Облачные сохранения"
                            )
                        }
                        if game.gamepad == "1" {
                            BadgeCircle(
                                icon: "gamecontroller",
                                accessibilityLabel: "Поддержка геймпада"
                            )
                        }
                    }
                    .padding(Theme.smallSpacing)
                }
                .aspectRatio(16 / 9, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))

                Text(game.name)
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(2)
                    // Reserve enough vertical space for two lines so SwiftUI
                    // does not truncate to one line with "…".
                    .frame(minHeight: Theme.minFocusHeight * 0.8)

                if let price = game.minPrice {
                    Text("от \(price, specifier: "%.0f") ₽/час")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }

    @ViewBuilder
    private var posterImage: some View {
        Group {
            if let imageString = game.images.first,
               let url = URL(string: imageString, relativeTo: FogPlayHost.fogplay.baseURL) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Rectangle().fill(Theme.cardSurface)
                }
            } else {
                Rectangle().fill(Theme.cardSurface)
            }
        }
    }
}

/// Material circle badge placed over a poster image.
/// State is conveyed by icon + accessibility label, never colour alone.
private struct BadgeCircle: View {
    let icon: String
    let accessibilityLabel: String

    var body: some View {
        Image(systemName: icon)
            .font(Theme.bodyFont)
            .foregroundStyle(Theme.primaryText)
            .padding(Theme.smallSpacing / 2)
            .background(.ultraThinMaterial)
            .clipShape(Circle())
            .accessibilityLabel(Text(accessibilityLabel))
    }
}
=== END ===