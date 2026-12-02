import SwiftUI

/// Дизайн-система нового приложения — по образцу ОБЫЧНОЙ (телефонной)
/// версии клиента FogPlay (`ClientFogplaySP.apk`), а не TV-версии.
///
/// Всё взято из ресурсов APK:
/// - фон приложения: `#0f1012` (drawable/round_input — поле ввода),
///   карточки: `#40626c77` (`@color/dark`, скругление 26dp),
/// - текст: `@color/paper` `#fafafa`, второстепенный `@color/gray`
///   `#969fa8`, подписи `#7297b1`, подсказки `#626c77`,
/// - акцент МТС: `@color/brand` / `control_primary_active` `#ff0032`
///   (кнопки и активная вкладка),
/// - зелёный: `lime` `#0be949`, `text_light_positive` `#12b23f`,
///   пинг `#26cd58`, чип сейвов `#04aa42`,
/// - синий: `link` `#45b6fc`, чип лаунчеров `#007cff`, тег Steam
///   `#3d77c0`, тёмный чип `#474a4c`,
/// - фокус (drawable/bg_tv_focus): белая обводка 2dp + белая заливка 10%.
enum Theme {

    // MARK: - Цвета (из ресурсов обычной версии)

    /// Фон приложения.
    static let background = Color(red: 0x0f / 255, green: 0x10 / 255, blue: 0x12 / 255)
    /// Карточка (@color/dark #40626c77 — плотный аналог для tvOS).
    static let card = Color(red: 0x24 / 255, green: 0x27 / 255, blue: 0x2b / 255)
    /// Карточка сервера (#25626c77 — плотный аналог).
    static let cardServer = Color(red: 0x1b / 255, green: 0x1d / 255, blue: 0x21 / 255)
    /// Приподнятая поверхность / поля ввода (#0f1012 → светлее).
    static let cardRaised = Color(red: 0x16 / 255, green: 0x19 / 255, blue: 0x1c / 255)
    /// Основной текст (@color/paper).
    static let textPrimary = Color(red: 0xfa / 255, green: 0xfa / 255, blue: 0xfa / 255)
    /// Второстепенный текст (@color/gray).
    static let textSecondary = Color(red: 0x96 / 255, green: 0x9f / 255, blue: 0xa8 / 255)
    /// Подписи полей (#7297b1).
    static let label = Color(red: 0x72 / 255, green: 0x97 / 255, blue: 0xb1 / 255)
    /// Подсказки в полях (#626c77).
    static let hint = Color(red: 0x62 / 255, green: 0x6c / 255, blue: 0x77 / 255)
    /// Акцент МТС (@color/brand).
    static let accent = Color(red: 1.0, green: 0x00 / 255, blue: 0x32 / 255)
    /// Позитивный результат (@color/text_light_positive).
    static let positive = Color(red: 0x12 / 255, green: 0xb2 / 255, blue: 0x3f / 255)
    /// Ярко-зелёный (@color/lime — цены, пинг).
    static let lime = Color(red: 0x0b / 255, green: 0xe9 / 255, blue: 0x49 / 255)
    /// Зелёный пинг (#26cd58).
    static let pingGood = Color(red: 0x26 / 255, green: 0xcd / 255, blue: 0x58 / 255)
    /// Предупреждение (высокий пинг).
    static let warning = Color(red: 0xf9 / 255, green: 0x57 / 255, blue: 0x21 / 255)
    /// Опасное действие (@color/negative).
    static let destructive = Color(red: 0xf9 / 255, green: 0x57 / 255, blue: 0x21 / 255)
    /// Ссылка (@color/link).
    static let link = Color(red: 0x45 / 255, green: 0xb6 / 255, blue: 0xfc / 255)
    /// Чип «Другие лаунчеры» (#007cff).
    static let chipBlue = Color(red: 0x00 / 255, green: 0x7c / 255, blue: 0xff / 255)
    /// Чип «Сейвы в облаке МТС» (#04aa42).
    static let chipGreen = Color(red: 0x04 / 255, green: 0xaa / 255, blue: 0x42 / 255)
    /// Тег Steam (#3d77c0).
    static let chipSteam = Color(red: 0x3d / 255, green: 0x77 / 255, blue: 0xc0 / 255)
    /// Тёмный чип (#474a4c).
    static let chipDark = Color(red: 0x47 / 255, green: 0x4a / 255, blue: 0x4c / 255)

    // MARK: - Геометрия (dp из APK → точки tvOS)

    /// Безопасная зона от краёв экрана.
    static let safeInset: CGFloat = 60
    /// Радиус карточки сервера (26dp).
    static let radiusCard: CGFloat = 26
    /// Радиус карточки игры / фокуса (12dp).
    static let radiusSmall: CGFloat = 12
    /// Радиус панели.
    static let radiusPanel: CGFloat = 24
    /// Промежуток между карточками.
    static let gridSpacing: CGFloat = 28
    /// Карточек в ряд.
    static let columns = 6

    // MARK: - Типографика (системная, как в приложении — mts_wide/mts_compact)

    static let screenTitle = Font.largeTitle
    static let sectionTitle = Font.title2
    static let cardTitle = Font.headline
    static let body = Font.body
    static let secondary = Font.callout
    static let badge = Font.caption
}

/// Фон приложения: ровный тёмный (#0f1012), как в обычной версии.
///
/// В телефонной версии нет градиента — фон плоский, поэтому и здесь без
/// градиентных оверлеев: ZStack из больших кругов раздувает раскладку
/// (правило DS-05), а Gradient-фон не соответствует оригиналу.
struct AppBackground: View {
    var body: some View {
        Theme.background
            .ignoresSafeArea()
    }
}