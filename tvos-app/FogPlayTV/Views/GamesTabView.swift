import SwiftUI
import FogPlayCore

/// «Игры» — каталог: сетка карточек 6 в ряд и переход к выбору компьютера.
///
/// По навыку `tvos-design`: 5–7 карточек в ряд и воздух между ними
/// (DISTANCE-05), отступы и безопасная зона — из `DS` (DISTANCE-06), подъём
/// и параллакс карточки при фокусе даёт система (FOCUS-01/04), прокрутка
/// идёт только движением фокуса (REMOTE-01) — поэтому на пустом каталоге
/// остаётся фокусная цель, иначе экран не прокручивается вовсе.
struct GamesTabView: View {
    @EnvironmentObject private var controller: SessionController

    /// Игра, для которой открыт экран выбора компьютера.
    @State private var pickerGame: FogplayGame?

    /// Колонки сетки каталога: число и промежуток — токены `DS`.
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
                }
            }
            .padding(.horizontal, DS.safeInset)
            .navigationTitle("Игры")
        }
        // Экран игры открывается шторкой: `.navigationDestination(item:)`,
        // подвешенный к NavigationStack снаружи, на tvOS не срабатывает —
        // тап по карточке не открывал экран (баг, воспроизводился в 4.2 и
        // 5.1). Шторка — модальный механизм, он не зависит от стека
        // навигации; закрывается кнопкой Menu/Back.
        .sheet(item: $pickerGame) { game in
            // Свой NavigationStack внутри шторки — иначе у экрана игры нет
            // ни заголовка, ни кнопки <Обновить> (в шторке стека нет).
            NavigationStack {
                GameServerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    /// Пустой каталог: текст остаётся фокусной целью — на tvOS `ScrollView`
    /// прокручивается только перемещением фокуса (REMOTE-01), и без
    /// фокусных элементов экран не прокручивается.
    private var emptyState: some View {
        Text(controller.isBusy ? "Загружаем каталог…" : "Каталог пуст")
            .font(DS.body)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable(true)
    }
}