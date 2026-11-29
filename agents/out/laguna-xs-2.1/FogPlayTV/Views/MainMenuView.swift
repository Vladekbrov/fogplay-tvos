import SwiftUI

/// Main shell with tab navigation for the FogPlay app.
/// Features rounded pill tab bar at top, 4 sections, and persistent selection.
struct MainShell: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedIndex: Int = 0
    
    // Persist tab selection to UserDefaults
    private let tabSelectionKey = "SelectedTabIndex"
    
    init() {
        // Initialize from UserDefaults
        _selectedIndex = State(initialValue: UserDefaults.standard.integer(forKey: "SelectedTabIndex"))
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Tab bar at top
                TabBar(selectedIndex: $selectedIndex)
                
                // Content area
                TabView(selection: $selectedIndex) {
                    CatalogScreen()
                        .tag(0)
                    
                    LibraryScreen()
                        .tag(1)
                    
                    ComputersScreen()
                        .tag(2)
                    
                    ProfileScreen()
                        .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: selectedIndex) { newValue in
                UserDefaults.standard.set(newValue, forKey: tabSelectionKey)
            }
        }
        .background {
            AppBackground()
        }
    }
}

/// Tab bar component with rounded pill styling
struct TabBar: View {
    @Binding var selectedIndex: Int
    
    private let tabs = ["Игры", "Я играл", "Компьютеры", "Профиль"]
    
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, title in
                    TabItem(
                        title: title,
                        isSelected: selectedIndex == index
                    )
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: Theme.animationDuration)) {
                            selectedIndex = index
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.safeArea)
            .padding(.vertical, 8)
            .padding(.bottom, 16)
        }
        .scrollDisabled(true)
    }
}

/// Individual tab item with selection state
struct TabItem: View {
    let title: String
    let isSelected: Bool
    
    var body: some View {
        Text(title)
            .font(.title3)
            .foregroundColor(isSelected ? Theme.mtsRed : Theme.textPrimary)
            .padding(.vertical, 8)
            .padding(.horizontal, 24)
            .background(
                Capsule()
                    .fill(isSelected ? Theme.mtsRed.opacity(0.3) : Color.clear)
                    .overlay(
                        Capsule()
                            .stroke(isSelected ? Theme.mtsRed : Color.clear, lineWidth: 2)
                    )
            )
    }
}
