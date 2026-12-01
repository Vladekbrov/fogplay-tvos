import SwiftUI

/// Дизайн-система нового приложения.
///
/// Основа — fogplay.mts.ru: белые карточки на тёмном фоне, красный акцент
/// МТС, крупные обложки, жанровые чипы. Всё переведено в нативные для tvOS
/// формы: фокусное движение, крупные цели, системная типографика.
enum Theme {

    // MARK: - Цвета (из сайта МТС)

    /// Акцент МТС — красный с сайта (`#ff0032` в Android TV-версии).
    static let accent = Color(red: 1.0, green: 0.0, blue: 0x32 / 255)
    /// Тёмно-красный для градиентного фона.
    static let accentDeep = Color(red: 0.35, green: 0.0, blue: 0.08)
    /// Фон приложения.
    static let background = Color.black
    /// Карточка (белая на сайте → на tvOS тёмная поверхность).
    static let card = Color(white: 0.10)
    /// Приподнятая поверхность.
    static let cardRaised = Color(white: 0.16)
    /// Основной текст.
    static let textPrimary = Color.white
    /// Второстепенный текст.
    static let textSecondary = Color(white: 0.62)
    /// Успех (зелёная кнопка подключения с сайта).
    static let positive = Color(red: 0.16, green: 0.78, blue: 0.32)
    /// Предупреждение (высокий пинг).
    static let warning = Color(red: 1.0, green: 0.62, blue: 0.0)
    /// Опасное действие.
    static let destructive = Color(red: 1.0, green: 0.27, blue: 0.23)

    // MARK: - Геометрия

    /// Безопасная зона от краёв экрана.
    static let safeInset: CGFloat = 60
    /// Радиус карточки.
    static let radiusCard: CGFloat = 14
    /// Радиус панели.
    static let radiusPanel: CGFloat = 24
    /// Промежуток между карточками.
    static let gridSpacing: CGFloat = 28
    /// Карточек в ряд.
    static let columns = 6

    // MARK: - Типографика (системная)

    static let screenTitle = Font.largeTitle
    static let sectionTitle = Font.title2
    static let cardTitle = Font.headline
    static let body = Font.body
    static let secondary = Font.callout
    static let badge = Font.caption
}

/// Фон приложения: чёрно-красный градиент с красным свечением.
///
/// Построен на Shape (LinearGradient + RadialGradient-оверлей), НЕ на ZStack
/// из больших кругов: ZStack принимает размер union своих детей и раздувает
/// раскладку далеко за экран.
struct AppBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Theme.background, Theme.accentDeep, Theme.background],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(
            RadialGradient(
                colors: [Theme.accent.opacity(0.22), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 900
            )
        )
        .ignoresSafeArea()
    }
}