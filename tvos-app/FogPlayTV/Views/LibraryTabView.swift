import SwiftUI
import FogPlayCore

/// Вкладка «Моя библиотека» — игры из `GET /api/content/library/`.
struct LibraryTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var pickerGame: FogplayGame?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Design.gridSpacing),
        count: Design.catalogColumns
    )

    var body: some View {
        // Пуш-навигация, а не модальное окно (REMOTE-02).
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: Design.gridSpacing) {
                    ForEach(controller.libraryGames, id: \.id) { game in
                        GameCardView(game: game) {
                            pickerGame = game
                        }
                    }
                }
                .padding(.horizontal, Design.safeInset)
                .padding(.vertical, 24)
            }
            .overlay {
                if controller.libraryGames.isEmpty {
                    VStack(spacing: 16) {
                        if controller.isBusy {
                            ProgressView()
                        }
                        Text(controller.libraryStatusText.isEmpty
                             ? "Библиотека пуста" : controller.libraryStatusText)
                            .font(Design.body)
                            .foregroundStyle(.secondary)
                            .focusable(true)
                    }
                }
            }
            .navigationDestination(item: $pickerGame) { game in
                ComputerPickerView(game: game)
                    .environmentObject(controller)
            }
        }
        .onAppear { controller.loadLibrary() }
    }
}