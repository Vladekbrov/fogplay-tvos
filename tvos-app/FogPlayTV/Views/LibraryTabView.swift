import SwiftUI
import FogPlayCore

/// Вкладка «Моя библиотека» — игры из `GET /api/content/library/`.
struct LibraryTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var pickerGame: FogplayGame?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 20), count: 6)

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(controller.libraryGames, id: \.id) { game in
                    GameCardView(game: game) {
                        pickerGame = game
                    }
                }
            }
            .padding(.horizontal, 60)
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
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .focusable(true)
                }
            }
        }
        .sheet(item: $pickerGame) { game in
            ComputerPickerView(game: game)
                .environmentObject(controller)
        }
        .onAppear { controller.loadLibrary() }
    }
}