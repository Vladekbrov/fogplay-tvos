import SwiftUI
import FogPlayCore

/// «Игры» — каталог: сетка карточек 6 в ряд с системным подъёмом на фокусе.
///
/// По `tvos-design`: 5–7 карточек в ряд на экран (DISTANCE-05), отступы —
/// из дизайн-системы `DS` (DISTANCE-06), подъём и параллакс на фокусе даёт
/// система (FOCUS-01/04), а фокусная цель есть всегда — иначе `ScrollView`
/// на tvOS не прокручивается (REMOTE-01).
struct GamesTabView: View {
    @EnvironmentObject private var controller: SessionController

    /// Игра, для которой открываем экран выбора сервера.
    @State private var pickerGame: FogplayGame?

    /// Колонки каталога: сколько в ряд — из дизайн-системы.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: DS.gridSpacing), count: DS.catalogColumns)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if controller.games.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: DS.gridSpacing) {
                        ForEach(controller.games, id: \.id) { game in
                            GameCardView(game: game) { pickerGame = game }
                        }
                    }
                    // Нижний запас: последний ряд не должен быть срезан
                    // краем экрана — его можно докрутить фокусом.
                    .padding(.bottom, 140)
                }
            }
            .padding(.horizontal, DS.safeInset)
            .navigationTitle("Игры")
            // Экран игры — отдельный раздел стека вкладки. Модификатор
            // назначения обязательно ВНУТРИ `NavigationStack`: снаружи он
            // на tvOS не срабатывает, и тап по карточке ничего не открывал
            // (баг, виденный пользователем в сборках 4.2 и 5.1).
            .navigationDestination(item: $pickerGame) { game in
                GameServerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    /// Состояние пустого каталога: текст-заглушка фокусируемый — иначе
    /// на tvOS `ScrollView` без фокусных целей не прокручивается.
    private var emptyState: some View {
        Text(controller.isBusy ? "Загружаем каталог…" : "Каталог пуст")
            .font(DS.body)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable(true)
    }
}