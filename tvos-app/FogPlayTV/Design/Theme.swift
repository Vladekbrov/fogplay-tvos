import SwiftUI

/// Дизайн-система приложения (DS 2.0) — Apple HIG для tvOS.
///
/// Экран Apple TV: 1920×1080 pt (4K — те же pt). Всё в пунктах, раскладки
/// гибкие, поэтому масштабируются на 4K без изменений.
///
/// Опора: навык `tvos-design` (FOCUS-01..09, REMOTE-01..08, DISTANCE-01..07,
/// TAB-01..06, ACCESS-01..07), официальный документ Apple «Adopting Liquid
/// Glass» и tvOS 26 Release Notes.
///
/// Три группы токенов: цвет/поверхности, типографика, геометрия/движение.
/// Типографика — ТОЛЬКО системные `Font.TextStyle` (DISTANCE-01: тело ≥29pt),
/// никакого хардкода размеров шрифтов.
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
    /// Вертикальный ритм внутри секций.
    static let sectionSpacing: CGFloat = 20
    /// Внутренний отступ карточки/строки.
    static let cardPadding: CGFloat = 24

    // MARK: - Типографика (системные стили, никакого хардкода pt)

    /// Крупный заголовок (имя игры).
    static let display = Font.largeTitle
    /// Заголовок экрана.
    static let screenTitle = Font.largeTitle
    /// Заголовок секции.
    static let sectionTitle = Font.title3
    /// Название на карточке.
    static let cardTitle = Font.headline
    /// Цена/второстепенный текст на карточке.
    static let cardSubtitle = Font.subheadline
    /// Основной текст (≥29pt на tvOS).
    static let body = Font.body
    /// Второстепенный текст.
    static let secondary = Font.callout
    /// Метки на плашках.
    static let badge = Font.caption

    // MARK: - Поверхности и цвета

    /// Фон приложения — тёмная тема tvOS.
    static let background = Color.black
    /// Акцент МТС — из Android TV-версии клиента (`brand` #ff0032).
    static let brand = Color(red: 1.0, green: 0.0, blue: 0x32 / 255)
    /// Полупрозрачный акцент для glow-кругов фона (#45ff0032 в APK).
    static let brandGlow = Color(red: 1, green: 0, blue: 0x32 / 255).opacity(0.27)
    /// Нажатый акцент.
    static let brandPressed = Color(red: 0.78, green: 0.0, blue: 0.16)
    /// Вторичный фон (карточки, строки) — контент-слой.
    static let cardBackground = Color(white: 0.10)
    /// Приподнятая поверхность (наведение/выделение).
    static let surfaceRaised = Color(white: 0.16)
    /// Интерактивный акцент (iOS system blue) — для нейтральных действий.
    static let accent = Color(red: 0.0, green: 0.478, blue: 1.0)
    /// Успех.
    static let positive = Color(red: 0.15, green: 0.80, blue: 0.35)
    /// Предупреждение (высокий пинг).
    static let warning = Color(red: 1.0, green: 0.62, blue: 0.0)
    /// Опасное действие.
    static let destructive = Color(red: 1.0, green: 0.27, blue: 0.23)
    /// Основной текст.
    static let textPrimary = Color.white
    /// Второстепенный текст.
    static let textSecondary = Color(white: 0.62)

    // MARK: - Движение

    /// Стандартная анимация фокуса.
    static let focusAnimation: Animation = .easeOut(duration: 0.15)

    // MARK: - Форматирование живых чисел

    /// Формат цены: «120», а не «120.00».
    static let priceFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    /// Цена сервера/игры строкой: «от 120 ₽/час».
    static func priceText(_ value: Double?, prefix: String = "от ") -> String {
        guard let value else { return "Цена по тарифу" }
        let amount = priceFormatter.string(from: NSNumber(value: value)) ?? "\(Int(value))"
        return "\(prefix)\(amount) ₽/час"
    }
}