import SwiftUI
import FogPlayCore

/// Вкладка «Игры»: сетка 6 в ряд, полный каталог со всеми страницами.
struct GamesTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var pickerGame: FogplayGame?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Design.gridSpacing),
        count: Design.catalogColumns
    )

    var body: some View {
        // Пуш-навигация, а не модальное окно: экран игры — такой же экран
        // стека, назад уходит кнопкой «Назад» на пульте (REMOTE-02).
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: Design.gridSpacing) {
                    ForEach(controller.games, id: \.id) { game in
                        GameCardView(game: game) {
                            pickerGame = game
                        }
                    }
                }
                .padding(.horizontal, Design.safeInset)
                .padding(.vertical, 24)
            }
            .overlay {
                if controller.games.isEmpty {
                    emptyState
                }
            }
            .navigationDestination(item: $pickerGame) { game in
                ComputerPickerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            if controller.isBusy {
                ProgressView()
                Text("Загружаем каталог…")
                    .font(Design.body)
                    .foregroundStyle(.secondary)
            } else {
                Text(controller.statusText.isEmpty ? "Каталог пуст" : controller.statusText)
                    .font(Design.body)
                    .foregroundStyle(.secondary)
                    .focusable(true)
            }
        }
    }
}