import SwiftUI
import FogPlayCore

/// Пункты главного меню — как в Android TV-версии (боковой сайдбар):
/// Игры / Я играл / Компьютеры / Профиль.
enum MainTab: String, CaseIterable {
    case games, library, sessions, profile

    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Я играл"
        case .sessions: return "Компьютеры"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .games: return "gamecontroller"
        case .library: return "books.vertical"
        case .sessions: return "desktopcomputer"
        case .profile: return "person.crop.circle"
        }
    }
}

/// Главное меню приложения.
///
/// Каркас — **чистый SwiftUI**, без `UITabBarController` и
/// `UIViewControllerRepresentable`. Причина: на tvOS `UIViewControllerRepresentable`
/// берёт размер из `preferredContentSize` контроллера, а не из доступного
/// места, поэтому весь UIKit-каркас рисовался прямоугольником по центру
/// экрана с системным размытым фоном по краям («меню в рамке»), и та же
/// hosted-дерево ломала навигацию по карточкам. SwiftUI-верстка внутри
/// `WindowGroup` всегда занимает окно целиком, и `.navigationDestination`
/// в ней работает штатно.
///
/// Внешний вид сохранён как в v4.2: панель пунктов сверху, подпись у каждого
/// пункта, системный материал, токены дизайн-системы `DS`.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var tab: MainTab = .games

    var body: some View {
        VStack(spacing: 0) {
            // Панель во всю ширину экрана (как системная панель вкладок tvOS),
            // поэтому боковых отступов у неё нет — только небольшой зазор снизу.
            TopTabBar(selection: $tab)
                .padding(.bottom, 8)

            Group {
                switch tab {
                case .games:
                    GamesTabView()
                case .library:
                    LibraryTabView()
                case .sessions:
                    SessionsTabView()
                case .profile:
                    ProfileTabView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.background)
        .onAppear {
            controller.refreshActiveSessions()
            // TAB-06: выбранный пункт запоминается между запусками.
            let saved = UserDefaults.standard.string(forKey: "mainTab") ?? ""
            if let restored = MainTab(rawValue: saved) { tab = restored }
        }
    }
}

/// Панель пунктов главного меню — **во всю ширину экрана**, как системная
/// панель вкладок tvOS: материал на всю ширину, пункты распределены по
/// ширине, у каждого иконка и подпись, выбранный подсвечен.
struct TopTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                    UserDefaults.standard.set(tab.rawValue, forKey: "mainTab")
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.icon)
                            .font(DS.cardSubtitle)
                        Text(tab.title)
                            .font(DS.secondary)
                    }
                    .foregroundStyle(selection == tab ? .white : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(
                        selection == tab ? Color.white.opacity(0.16) : Color.clear,
                        in: Capsule()
                    )
                    .accessibilityLabel(tab.title)
                }
                .buttonStyle(.card)
            }
        }
        .padding(.horizontal, 24)
        .background(.ultraThickMaterial)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)
        }
    }
}