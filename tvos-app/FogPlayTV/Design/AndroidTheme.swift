import SwiftUI

/// Тема, слизанная с Android TV-версии клиента (ClientFogplayTV.apk).
///
/// Значения взяты из `res/values/colors.xml` и layout'ов APK:
/// - `sidebar` / `background_inverted` — #1d2023 (фон и боковое меню);
/// - `paper` — #fafafa (текст);
/// - `brand` — #ff0032 (акцент МТС), в APK ещё и glow-круги #45ff0032;
/// - `background_dark_alfa_25` — #25626c77 (карточки компьютеров);
/// - радиусы: 26dp карточка компьютера, 12dp карточка игры, 16dp баннер.
///
/// tvOS-эквиваленты: те же цвета, та же сетка, нативный таб-бар сверху
/// (на tvOS он и есть аналог leanback-сайдбара).
enum AT {
    /// Фон приложения и «сайдбар».
    static let background = Color(red: 0x1d / 255, green: 0x20 / 255, blue: 0x23 / 255)
    /// Основной текст.
    static let paper = Color(red: 0xfa / 255, green: 0xfa / 255, blue: 0xfa / 255)
    /// Акцент МТС.
    static let brand = Color(red: 0xff / 255, green: 0x00 / 255, blue: 0x32 / 255)
    /// Полупрозрачный акцент для glow-кругов (#45ff0032 в APK).
    static let brandGlow = Color(red: 1, green: 0, blue: 0x32 / 255).opacity(0.27)
    /// Карточка компьютера (#25626c77).
    static let card = Color(red: 0x62 / 255, green: 0x6c / 255, blue: 0x77 / 255, opacity: 0x25 / 255)
    /// Второстепенный текст.
    static let textSecondary = Color(red: 0x62 / 255, green: 0x6c / 255, blue: 0x77 / 255)

    /// Радиус карточки компьютера (26dp).
    static let radiusCard: CGFloat = 26
    /// Радиус карточки игры (12dp).
    static let radiusGame: CGFloat = 12
    /// Радиус баннера (16dp).
    static let radiusBanner: CGFloat = 16
}

/// Фон приложения в стиле Android TV: тёмный + два красных glow-круга
/// (в APK это `activity_tv.xml`: круг 500dp справа сверху и 1300dp слева
/// снизу, оба #45ff0032).
struct AndroidTVBackground: View {
    var body: some View {
        ZStack {
            AT.background.ignoresSafeArea()

            Circle()
                .fill(AT.brandGlow)
                .frame(width: 900, height: 900)
                .offset(x: 620, y: -460)
                .blur(radius: 60)

            Circle()
                .fill(AT.brandGlow)
                .frame(width: 1400, height: 1400)
                .offset(x: -700, y: 560)
                .blur(radius: 80)
        }
    }
}

/// Тёмная теема таб-бара в цветах Android TV.
func styleTabBar(_ tabBar: UITabBar) {
    let appearance = UITabBarAppearance()
    appearance.configureWithOpaqueBackground()
    appearance.backgroundColor = UIColor(AT.background)
    appearance.stackedLayoutAppearance.normalTitleTextAttributes = [
        .foregroundColor: UIColor(AT.textSecondary)
    ]
    appearance.stackedLayoutAppearance.selectedTitleTextAttributes = [
        .foregroundColor: UIColor(AT.brand)
    ]
    appearance.stackedLayoutAppearance.normalIconColor = UIColor(AT.textSecondary)
    appearance.stackedLayoutAppearance.selectedIconColor = UIColor(AT.brand)
    tabBar.standardAppearance = appearance
    tabBar.scrollEdgeAppearance = appearance
    tabBar.tintColor = UIColor(AT.brand)
    tabBar.unselectedItemTintColor = UIColor(AT.textSecondary)
}