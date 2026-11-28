import SwiftUI
import FogPlayCore

/// Вкладка «Игры»: сетка 6 в ряд, полный каталог со всеми страницами.
struct GamesTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var pickerGame: FogplayGame?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 20), count: 6)

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(controller.games, id: \.id) { game in
                    GameCardView(game: game) {
                        pickerGame = game
                    }
                }
            }
            .padding(.horizontal, 60)
            .padding(.vertical, 24)
        }
        .overlay {
            if controller.games.isEmpty {
                emptyState
            }
        }
        .sheet(item: $pickerGame) { game in
            ComputerPickerView(game: game)
                .environmentObject(controller)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            if controller.isBusy {
                ProgressView()
                Text("Загружаем каталог…")
                    .foregroundStyle(.secondary)
            } else {
                Text(controller.statusText.isEmpty ? "Каталог пуст" : controller.statusText)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .focusable(true)
            }
        }
    }
}