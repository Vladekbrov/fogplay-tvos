import SwiftUI

/// Дизайн-система iOS-приложения — по концепту GigaStudio
/// (`gigastudio-70d79a22`, `tailwind.config.ts` + `globals.css`).
///
/// Токены взяты один в один:
/// - фон `bg-[#05060c]`, акцент `tint` = iOS blue `#0A84FF`,
/// - iOS-палитра: green/indigo/orange/pink/purple/red/yellow/gray,
/// - подписи `label-secondary` rgba(235,235,245,.6), `tertiary` (.3),
/// - заливки `fills-1/2/3` (rgba(120,120,128,.36/.32/.24)),
/// - разделитель `separator` rgba(84,84,88,.65),
/// - стекло: градиент белым 16%→6% + blur 28 + обводка 16%,
/// - «линза» активной вкладки: белое 22% + blur 8,
/// - фоновые пятна: cyan-500/20 и fuchsia-500/20 с размытием 140.
enum Theme {

    // MARK: - Цвета концепта

    /// Фон приложения (`bg-[#05060c]`).
    static let background = Color(red: 0x05 / 255, green: 0x06 / 255, blue: 0x0c / 255)
    /// Акцент (`tint`, iOS blue).
    static let tint = Color(red: 0x0A / 255, green: 0x84 / 255, blue: 0xFF / 255)
    /// iOS-палитра.
    static let iosGreen = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
    static let iosIndigo = Color(red: 0x5E / 255, green: 0x5C / 255, blue: 0xE6 / 255)
    static let iosOrange = Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255)
    static let iosPink = Color(red: 0xFF / 255, green: 0x37 / 255, blue: 0x5F / 255)
    static let iosPurple = Color(red: 0xBF / 255, green: 0x5A / 255, blue: 0xF2 / 255)
    static let iosRed = Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3A / 255)
    static let iosYellow = Color(red: 0xFF / 255, green: 0xD6 / 255, blue: 0x0A / 255)
    static let iosGray = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)

    /// Второстепенный текст (`label-secondary`).
    static let labelSecondary = Color.white.opacity(0.6)
    /// Третичный текст (`label-tertiary`).
    static let labelTertiary = Color.white.opacity(0.3)

    /// Заливки (`fills-1/2/3`).
    static let fill1 = Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255).opacity(0.36)
    static let fill2 = Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255).opacity(0.32)
    static let fill3 = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.24)

    /// Разделитель (`separator`).
    static let separator = Color(red: 84 / 255, green: 84 / 255, blue: 88 / 255).opacity(0.65)

    // MARK: - Геометрия (dp концепта → точки iOS)

    /// Боковой отступ экрана (px-5).
    static let gutter: CGFloat = 20
    /// Радиус карточки (rounded-[14px]).
    static let radiusCard: CGFloat = 14
    /// Радиус баннера (rounded-[1.25rem]).
    static let radiusBanner: CGFloat = 20
    /// Радиус панели вкладок (rounded-[2rem]).
    static let radiusTabBar: CGFloat = 32

    // MARK: - Типографика (размеры концепта)

    static let screenTitle = Font.system(size: 32, weight: .bold)
    static let sectionTitle = Font.system(size: 20, weight: .bold)
    static let bodyLarge = Font.system(size: 17, weight: .semibold)
    static let body = Font.system(size: 15)
    static let bodyMedium = Font.system(size: 13, weight: .medium)
    static let caption = Font.system(size: 11)
    static let priceLarge = Font.system(size: 26, weight: .bold)
}

/// Единый формат цены. Сырая интерполяция `\(Double)` в русской локали
/// даёт «35,0000000» — поэтому все цены идут через этот хелпер.
enum PriceFormat {
    /// «35 ₽/час».
    static func perHour(_ value: Double?) -> String {
        guard let value else { return "по тарифу" }
        return "\(Int(value.rounded())) ₽/час"
    }

    /// «от 35 ₽/час».
    static func from(_ value: Double?) -> String {
        guard let value else { return "по тарифу" }
        return "от \(Int(value.rounded())) ₽/час"
    }
}

/// Фон приложения: плоский `#05060c` + два размытых цветных пятна
/// (cyan и fuchsia), как в концепте.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.background
                .ignoresSafeArea()

            // Пятна концепта: blur 140, дрейфуют.
            Circle()
                .fill(Color.cyan.opacity(0.20))
                .frame(width: 480, height: 480)
                .blur(radius: 140)
                .offset(x: -160, y: -320)
                .ignoresSafeArea()

            Circle()
                .fill(Color(red: 0.85, green: 0.15, blue: 0.93).opacity(0.20))
                .frame(width: 480, height: 480)
                .blur(radius: 140)
                .offset(x: 160, y: 300)
                .ignoresSafeArea()
        }
    }
}

/// Визуальный язык iOS 26 (Liquid Glass) на стандартных материалах.
///
/// Почему не `glassEffect`: сборка идёт на Xcode 16.4 (SDK iOS 18.4), где
/// API Liquid Glass ещё не объявлены — код с ними не скомпилируется.
/// Внешний результат тот же: полупрозрачные размытые материалы, плавающие
/// панели, тонированные пилюли. Когда появится раннер с Xcode 26, эти
/// хелперы заменяются на `.glassEffect` одним местом.
extension View {
    /// Размытая подложка контрола, плавающего над контентом (стекло).
    @ViewBuilder
    func glassBackground(
        corner: CGFloat = 20,
        shape: GlassShape = .rounded
    ) -> some View {
        switch shape {
        case .rounded:
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                )
        case .circle:
            self.background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
    }

    /// Primary action: пилюля акцентом (в iOS 26 — `.glassProminent`).
    @ViewBuilder
    func prominentTint(_ tint: Color) -> some View {
        self.buttonStyle(.borderedProminent)
            .tint(tint)
            .buttonBorderShape(.capsule)
    }

    /// Secondary action: контурная пилюля (в iOS 26 — `.glass`).
    @ViewBuilder
    func glassOrBordered() -> some View {
        self.buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
    }
}

enum GlassShape {
    case rounded, circle
}