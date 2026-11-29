import SwiftUI

/// Catalog screen — "Игры" tab.
/// Shows a 6-column grid of game cards with explicit loading / error / empty states.
/// NavigationDestination for GameScreen is placed INSIDE the NavigationStack.
public struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.games.isEmpty && !hasLoaded {
                LoadingView("Загрузка каталога…")
            } else if let error = controller.errorText, controller.games.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.loadGames()
                }
            } else if controller.games.isEmpty {
                EmptyView(
                    systemImage: "square.grid.2x2",
                    title: "Каталог пуст",
                    subtitle: "Игры не найдены. Попробуйте обновить.",
                    actionLabel: "Обновить",
                    action: { controller.loadGames() }
                )
            } else {
                gameGrid
            }
        }
        .navigationTitle("Игры")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.loadGames()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .onAppear {
            if !hasLoaded {
                controller.loadGames()
                hasLoaded = true
            }
        }
    }

    // MARK: - Game Grid
    private var gameGrid: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.lg) {
                ForEach(controller.games) { game in
                    NavigationLink(value: game) {
                        GameCardView(game)
                    }
                    .buttonStyle(.card)
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationDestination(for: FogplayGame.self) { game in
            GameScreen(game: game)
        }
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: Theme.minFocusWidth), spacing: Theme.Spacing.lg), count: 6)
    }
}
