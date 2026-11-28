import SwiftUI
import FogPlayCore

/// Пункты главного меню (как в VLC на tvOS — круглый «пипеток» сверху).
enum MainTab: String, CaseIterable {
    case games, library, sessions, profile

    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Моя библиотека"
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

    /// «Компьютеры» и «Профиль» — только значком.
    var showLabel: Bool {
        switch self {
        case .games, .library: return true
        case .sessions, .profile: return false
        }
    }
}

/// Главное меню: сверху круглая панель пунктов, ниже — содержимое выбранного.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var tab: MainTab = .games

    var body: some View {
        VStack(spacing: 0) {
            TopTabBar(selection: $tab)
                .padding(.horizontal, 60)
                .padding(.top, 24)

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
        .onAppear {
            controller.refreshActiveSessions()
        }
    }
}

/// Круглая панель пунктов сверху — как в VLC на tvOS.
struct TopTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.icon)
                            .font(.title3)
                        if tab.showLabel {
                            Text(tab.title)
                                .font(.callout)
                        }
                    }
                    .padding(.horizontal, tab.showLabel ? 26 : 18)
                    .padding(.vertical, 12)
                    .background(
                        selection == tab ? Color.white.opacity(0.22) : Color.clear,
                        in: Capsule()
                    )
                    .foregroundStyle(selection == tab ? .white : .secondary)
                    // Для пунктов без видимого текста — подпись для VoiceOver.
                    .accessibilityLabel(tab.title)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThickMaterial, in: Capsule())
    }
}