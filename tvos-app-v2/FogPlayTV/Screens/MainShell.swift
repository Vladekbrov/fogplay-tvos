import SwiftUI

/// Оболочка приложения — три вкладки нижней навигации обычной версии
/// (`res/menu/bottom_navigation.xml`): «Игры» / «Я играл» / «Профиль».
///
/// Иконки — те же ресурсы, что в APK: `ic_play_size_24_style_fill`,
/// `icon_gamepad`, `ic_profile_size_24_style_outline`. На tvOS панель
/// вкладок сверху (нативный паттерн), выбор запоминается.
enum MainTab: String, CaseIterable, Identifiable {
    case games, library, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Я играл"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .games: return "gamecontroller.fill"
        case .library: return "clock.arrow.circlepath"
        case .profile: return "person.crop.circle"
        }
    }
}

struct MainShell: View {
    @EnvironmentObject private var store: SessionStore
    @State private var tab: MainTab = .games

    var body: some View {
        VStack(spacing: 0) {
            tabBar
                .padding(.horizontal, Theme.safeInset)
                .padding(.top, 24)
                .padding(.bottom, 16)

            Group {
                switch tab {
                case .games:
                    GamesScreen()
                case .library:
                    LibraryScreen()
                case .profile:
                    ProfileScreen()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            let saved = UserDefaults.standard.string(forKey: "mainTab") ?? ""
            if let restored = MainTab(rawValue: saved) { tab = restored }
        }
    }

    /// Активная вкладка красная (`control_active_tab_bar` #ff0032).
    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases) { item in
                Button {
                    tab = item
                    UserDefaults.standard.set(item.rawValue, forKey: "mainTab")
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.icon)
                            .font(Theme.secondary)
                        Text(item.title)
                            .font(Theme.secondary)
                    }
                    .foregroundStyle(tab == item ? .white : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        tab == item ? Theme.accent : Color.clear,
                        in: Capsule()
                    )
                    .accessibilityLabel(item.title)
                }
                .buttonStyle(.card)
            }
        }
        .padding(6)
        .background(.ultraThickMaterial, in: Capsule())
    }
}