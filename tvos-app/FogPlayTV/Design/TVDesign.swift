import SwiftUI

/// Дизайн-система приложения — Apple HIG для tvOS (скилл `tvos-design`).
///
/// Экран Apple TV: 1920×1080 pt (4K — те же pt). Всё в пунктах, раскладки
/// гибкие (Grid/ScrollView), поэтому масштабируются на 4K без изменений.
///
/// Опора: навыки `tvos-design` (49 правил HIG) и `liquid-glass`.
enum DS {

    // MARK: - Геометрия (DISTANCE-06: 60pt безопасная зона)

    /// Безопасная зона от краёв экрана.
    static let safeInset: CGFloat = 60
    /// Радиус карточки.
    static let radiusCard: CGFloat = 16
    /// Радиус панели/меню.
    static let radiusPanel: CGFloat = 24
    /// Радиус «пилюли».
    static let radiusPill: CGFloat = 999

    // MARK: - Сетка (DISTANCE-05: ряд из 5–7 карточек)

    /// Карточек в ряд каталога.
    static let catalogColumns = 6
    /// Промежуток между карточками.
    static let gridSpacing: CGFloat = 28
    /// Минимальный размер фокус-цели (FOCUS-05).
    static let cardMinWidth: CGFloat = 250
    static let cardMinHeight: CGFloat = 150

    // MARK: - Фокус (FOCUS-01)

    /// Масштаб фокусируемой карточки: 1.05–1.1 по HIG.
    static let focusScale: CGFloat = 1.05
    /// Стандартная анимация фокуса.
    static let focusAnimation: Animation = .easeOut(duration: 0.15)

    // MARK: - Типографика (DISTANCE-01/07: тело ≥29pt, заголовки крупнее)

    /// Заголовок экрана.
    static let screenTitle = Font.largeTitle
    /// Заголовок секции.
    static let sectionTitle = Font.title2
    /// Название на карточке.
    static let cardTitle = Font.headline
    /// Цена/второстепенный текст на карточке.
    static let cardSubtitle = Font.subheadline
    /// Основной текст.
    static let body = Font.body
    /// Второстепенный текст.
    static let secondary = Font.callout
    /// Метки на плашках.
    static let badge = Font.caption

    // MARK: - Цвета (системные, iOS-палитра)

    /// Фон приложения (tvOS — тёмная тема).
    static let background = Color.black
    /// Акцент МТС — из Android TV-версии клиента (`brand` #ff0032).
    static let brand = Color(red: 1.0, green: 0.0, blue: 0x32 / 255)
    /// Полупрозрачный акцент для glow-кругов фона (#45ff0032 в APK).
    static let brandGlow = Color(red: 1, green: 0, blue: 0x32 / 255).opacity(0.27)
    /// Вторичный фон (карточки).
    static let cardBackground = Color(white: 0.14)
    /// Акцент (iOS system blue).
    static let accent = Color(red: 0.0, green: 0.478, blue: 1.0)
    /// Успех.
    static let positive = Color(red: 0.15, green: 0.80, blue: 0.35)
    /// Предупреждение.
    static let warning = Color(red: 1.0, green: 0.62, blue: 0.0)
    /// Опасное действие.
    static let destructive = Color(red: 1.0, green: 0.27, blue: 0.23)
}

/// Состояние фокуса для карточки: масштаб + тень (FOCUS-01).
struct FocusScale: ViewModifier {
    let focused: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(focused ? DS.focusScale : 1.0)
            .shadow(
                color: .black.opacity(focused ? 0.5 : 0),
                radius: focused ? 20 : 0,
                y: focused ? 8 : 0
            )
            .animation(DS.focusAnimation, value: focused)
    }
}

extension View {
    /// Масштаб и тень по состоянию фокуса (FOCUS-01).
    func focusScale(_ focused: Bool) -> some View {
        modifier(FocusScale(focused: focused))
    }
}