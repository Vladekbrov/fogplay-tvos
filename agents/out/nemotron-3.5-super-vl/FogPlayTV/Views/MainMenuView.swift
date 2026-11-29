import SwiftUI

/// Main shell: rounded pill tab bar at the top with four sections.
/// The selected tab is remembered in UserDefaults.
/// Background is applied with `.background { AppBackground() }` on the root
/// view — never a ZStack of full-screen layers.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController

    /// Persists the last selected tab in UserDefaults.
    @AppStorage("selectedShellTab") private var selectedTabRaw: Int = Tab.games.rawValue

    private var selectedTab: Tab {
        get { Tab(rawValue: selectedTabRaw) ?? .games }
        set { selectedTabRaw = newValue.rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            TabBar(selected: Binding(
                get: { selectedTab },
                set: { selectedTab = $0 }
            ))

            ScrollView {
                switch selectedTab {
                case .games:
                    CatalogScreen()
                case .library:
                    LibraryScreen()
                case .computers:
                    ComputersScreen()
                case .profile:
                    ProfileScreen()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
    }
}
