import SwiftUI

/// Library screen — "Я играл" tab.
/// Shows user's library games with status text from controller.
/// Loads via controller.loadLibrary() on appear.
public struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.libraryGames.isEmpty && !hasLoaded {
                LoadingView("Загрузка библиотеки…")
            } else if let error = controller.errorText, controller.libraryGames.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.loadLibrary()
                }
            } else if controller.libraryGames.isEmpty {
                EmptyView(
                    systemImage: "gamecontroller",
                    title: "Библиотека пуста",
                    subtitle: "Здесь появятся игры, в которые вы играли.",
                    actionLabel: "Обновить",
                    action: { controller.loadLibrary() }
                )
            } else {
                libraryGrid
            }
        }
        .navigationTitle("Я играл")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if !controller.libraryStatusText.isEmpty {
                    Text(controller.libraryStatusText)
                        .font(Theme.Font.caption1)
                        .foregroundStyle(Theme.Color.contentTertiary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.loadLibrary()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .onAppear {
            if !hasLoaded {
                controller.loadLibrary()
                hasLoaded = true
            }
        }
    }

    // MARK: - Library Grid
    private var libraryGrid: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.lg) {
                ForEach(controller.libraryGames) { game in
                    NavigationLink(value: game) {
                        GameCardView(game, isInLibrary: true)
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
