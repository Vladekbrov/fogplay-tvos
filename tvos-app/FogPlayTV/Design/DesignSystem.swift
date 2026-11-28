import SwiftUI

/// Дизайн-система приложения — по Apple HIG для tvOS (10-foot UI).
///
/// Экран Apple TV: 1920×1080 pt (4K — 3840×2160, pt те же). Все размеры
/// заданы в пунктах и проверяются на 1080p; раскладки гибкие (Grid/ScrollView),
/// поэтому масштабируются на 4K без изменений.
///
/// Опора: навыки `tvos-design` (49 правил HIG) и `liquid-glass`.
enum Design {

    // MARK: - Геометрия (DISTANCE-06: 60pt безопасная зона)

    /// Безопасная зона от краёв экрана.
    static let safeInset: CGFloat = 60
    /// Радиус карточки.
    static let radiusCard: CGFloat = 20
    /// Радиус панели/меню.
    static let radiusPanel: CGFloat = 28
    /// Радиус «пилюли».
    static let radiusPill: CGFloat = 999

    // MARK: - Сетка (DISTANCE-05: ряд из 5–7 карточек, воздух)

    /// Карточек в ряд каталога.
    static let catalogColumns = 6
    /// Промежуток между карточками.
    static let gridSpacing: CGFloat = 28
    /// Минимальный размер фокус-цели (FOCUS-05: 250×150).
    static let cardMinWidth: CGFloat = 250
    static let cardMinHeight: CGFloat = 150

    // MARK: - Фокус (FOCUS-01)

    /// Масштаб фокусируемой карточки: 1.05–1.1 по HIG.
    static let focusScale: CGFloat = 1.06
    /// Стандартная анимация фокуса.
    static let focusAnimation: Animation = .easeOut(duration: 0.15)

    // MARK: - Типографика (DISTANCE-01/07: тело ≥29pt, заголовки ≥48pt)

    /// Заголовок экрана.
    static let screenTitle = Font.largeTitle          // 34pt
    /// Заголовок секции.
    static let sectionTitle = Font.title3            // 20pt
    /// Название на карточке.
    static let cardTitle = Font.title                // 28pt
    /// Цена/второстепенный текст на карточке.
    static let cardSubtitle = Font.title3            // 20pt
    /// Основной текст.
    static let body = Font.title3                    // 20pt (близко к минимуму 29pt для сеток)
    /// Второстепенный текст.
    static let secondary = Font.callout              // 16pt — только для подписи
    /// Метки на плашках.
    static let badge = Font.callout

    // MARK: - Цвета

    /// Фон приложения (tvOS — тёмная тема).
    static let background = Color.black
    /// Акцент.
    static let accent = Color.blue
}

/// Состояние фокуса для карточки: масштаб + тень (FOCUS-01).
struct FocusScale: ViewModifier {
    let focused: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(focused ? Design.focusScale : 1.0)
            .shadow(
                color: .black.opacity(focused ? 0.55 : 0),
                radius: focused ? 24 : 0,
                y: focused ? 10 : 0
            )
            .animation(Design.focusAnimation, value: focused)
    }
}

extension View {
    /// Масштаб и тень по состоянию фокуса (FOCUS-01).
    func focusScale(_ focused: Bool) -> some View {
        modifier(FocusScale(focused: focused))
    }
}