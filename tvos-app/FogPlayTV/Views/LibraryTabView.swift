import SwiftUI
import FogPlayCore

/// «Библиотека» — игры пользователя: та же сетка карточек и тот же переход
/// к выбору компьютера, что и в «Играх».
///
/// Отличия от каталога: список приходит из `libraryGames`
/// (`GET /api/content/library/`), грузится при появлении экрана, а статус
/// живёт в отдельном `libraryStatusText` — общий `statusText` занят
/// сессией и на этой вкладке не нужен.
///
/// По навыку `tvos-design`: 5–7 карточек в ряд и воздух между ними
/// (DISTANCE-05), отступы и безопасная зона — из `DS` (DISTANCE-06), подъём
/// и параллакс карточки при фокусе даёт система (FOCUS-01/04), прокрутка
/// идёт только движением фокуса (REMOTE-01) — поэтому на пустой библиотеке
/// остаётся фокусная цель, иначе экран не прокручивается вовсе.
struct LibraryTabView: View {
    @EnvironmentObject private var controller: SessionController

    /// Игра, для которой открыт экран выбора компьютера.
    @State private var pickerGame: FogplayGame?

    /// Колонки сетки: число и промежуток — токены `DS`.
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
                }
            }
            .padding(.horizontal, DS.safeInset)
            .navigationTitle("Библиотека")
            .onAppear { controller.loadLibrary() }
        }
        // Как и в каталоге: шторка вместо .navigationDestination(item:) —
        // на tvOS внешний модификатор не открывал экран игры.
        .sheet(item: $pickerGame) { game in
            NavigationStack {
                GameServerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    /// Что показать, когда список пуст: статус загрузки из контроллера
    /// («Игр: N», «Библиотека пуста», «Не удалось загрузить библиотеку»),
    /// а пока ответа нет — свою строку. Текст остаётся фокусной целью:
    /// на tvOS `ScrollView` прокручивается только перемещением фокуса
    /// (REMOTE-01).
    private var emptyTitle: String {
        if !controller.libraryStatusText.isEmpty { return controller.libraryStatusText }
        return controller.isBusy ? "Загружаем библиотеку…" : "Библиотека пуста"
    }

    private var emptyState: some View {
        Text(emptyTitle)
            .font(DS.body)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable(true)
    }
}