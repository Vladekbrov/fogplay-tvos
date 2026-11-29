
import SwiftUI

/// The main menu view of the FogPlay app, containing a tab bar for navigation between different sections.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            TabBar(
                selectedTab: selectedTab,
                tabs: ["Игры", "Я играл", "Компьютеры", "Профиль"],
                onTabChange: { index in
                    selectedTab = index
                    // Save the selected tab index to UserDefaults
                    UserDefaults.standard.set(index, forKey: "selectedTab")
                }
            )
            .padding(.top, Theme.safeAreaMargin)

            // Content area for the selected tab
            switch selectedTab {
            case 0:
                CatalogScreen()
            case 1:
                LibraryScreen()
            case 2:
                ComputersScreen()
            case 3:
                ProfileScreen()
            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .onAppear {
            // Load the saved tab index from UserDefaults
            selectedTab = UserDefaults.standard.integer(forKey: "selectedTab")
        }
    }
}
