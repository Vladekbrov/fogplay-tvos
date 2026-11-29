import SwiftUI
import FogPlayCore

/// «Я играл» — библиотека игр: та же сетка 6 в ряд и тот же экран игры,
/// но данные берём из `libraryGames` (`GET /api/content/library/`).
///
/// Список загружается при появлении вкладки, а статус показываем из
/// отдельного канала `libraryStatusText` — общий `statusText` занят
/// фазами сессии и стрима и text of stream leaked бы в эту вкладку.
struct LibraryTabView: View {
    @EnvironmentObject private var controller: SessionController

    /// Игра, для которой открываем экран выбора сервера.
    @State private var pickerGame: FogplayGame?

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: DS.gridSpacing), count: DS.catalogColumns)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if controller.libraryGames.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: DS.gridSpacing) {
                        ForEach(controller.libraryGames, id: \.id) { game in
                            GameCardView(game: game) { pickerGame = game }
                        }
                    }
                    .padding(.bottom, 140)
                }
            }
            .padding(.horizontal, DS.safeInset)
            .navigationTitle("Я играл")
            .onAppear { controller.loadLibrary() }
            // Как и в каталоге: экран игры — раздел стека вкладки, а не
            // модальная шторка.
            .navigationDestination(item: $pickerGame) { game in
                GameServerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    /// Состояние пустой библиотеки: свой статус, если он есть
    /// («Игр: N», «Библиотека пуста», «Не удалось загрузить библиотеку»),
    /// иначе — понятная заглушка. Фокусируемая, чтобы ScrollView
    /// прокручивался (REMOTE-01).
    private var emptyState: some View {
        Text(controller.libraryStatusText.isEmpty ? "Библиотека пуста" : controller.libraryStatusText)
            .font(DS.body)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable(true)
    }
}