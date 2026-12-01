import SwiftUI
import FogPlayCore

/// Оболочка приложения: вкладки «Игры» / «Серверы» / «Профиль» —
/// как разделы сайта fogplay.mts.ru.
///
/// Панель вкладок сверху (нативный паттерн tvOS), выбор запоминается.
enum MainTab: String, CaseIterable, Identifiable {
    case games, servers, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .games: return "Игры"
        case .servers: return "Серверы"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .games: return "gamecontroller"
        case .servers: return "desktopcomputer"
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
                .padding(.bottom, 12)

            Group {
                switch tab {
                case .games:
                    GamesScreen()
                case .servers:
                    ServersScreen()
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
                        tab == item ? Theme.accent.opacity(0.92) : Color.clear,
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