import SwiftUI
import FogPlayCore

/// Пункты главного меню — как в Android TV-версии (боковой сайдбар).
enum MainTab: String, CaseIterable {
    case games, library, sessions, profile

    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Библиотека"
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

/// Главное меню — один в один как Android TV-версия: слева тёмный сайдбар
/// (`activity_tv.xml`: `nav_bar` #1d2023, paddingHorizontal 20dp), справа
/// контент с красными glow-кругами (#45ff0032).
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var tab: MainTab = .games

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            content
        }
        .ignoresSafeArea()
    }

    // MARK: - Сайдбар (как nav_bar в Android TV)

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FogPlay")
                .font(AT.sidebarTitle)
                .foregroundStyle(AT.brand)
                .padding(.bottom, 24)

            ForEach(MainTab.allCases, id: \.self) { item in
                sidebarItem(item)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 48)
        .frame(width: AT.sidebarWidth)
        .background(AT.background)
    }

    private func sidebarItem(_ item: MainTab) -> some View {
        Button {
            tab = item
        } label: {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(tab == item ? AT.brand : .clear)
                    .frame(width: 4, height: 22)
                Image(systemName: item.icon)
                    .font(AT.sidebarItem)
                    .frame(width: 28)
                Text(item.title)
                    .font(AT.sidebarItem)
                Spacer(minLength: 0)
            }
            .foregroundStyle(tab == item ? AT.paper : AT.textSecondary)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(true)
    }

    // MARK: - Контент

    private var content: some View {
        ZStack {
            AndroidTVBackground()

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
        }
    }
}

private extension AT {
    /// Ширина сайдбара (leanback nav_bar ~200dp + отступы).
    static let sidebarWidth: CGFloat = 260
    /// Лого в сайдбаре.
    static let sidebarTitle = Font.title2.bold()
    /// Пункт сайдбара.
    static let sidebarItem = Font.headline
}