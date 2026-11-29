import SwiftUI

/// Rounded pill tab bar for the main shell navigation.
/// Positioned at the top of the screen with 4 sections.
struct TabBar: View {
    @Binding var selectedIndex: Int
    @EnvironmentObject private var controller: SessionController
    
    private let tabs: [(title: String, phase: MainShellPhase)] = [
        ("Игры", .catalog),
        ("Я играл", .library),
        ("Компьютеры", .sessions),
        ("Профиль", .profile)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Tab pills
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(tabs.enumerated()), id: \.element.phase) { index, tab in
                        TabItem(
                            title: tab.title,
                            isSelected: selectedIndex == index,
                            isFocused: focusIndex == index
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
            .focusable()
            .onFocusChange { focusedIndex in
                focusIndex = focusedIndex
            }
        }
        .frame(height: 100)
    }
    
    @State private var focusIndex: Int? = nil
}

/// Individual tab item with focus state
struct TabItem: View {
    let title: String
    let isSelected: Bool
    let isFocused: Bool
    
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
            .scaleEffect(isFocused ? 1.1 : 1.0)
            .shadow(
                color: isFocused ? Theme.focusHighlight : .clear,
                radius: isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Main Shell Phase

enum MainShellPhase: Hashable {
    case catalog
    case library
    case sessions
    case profile
}

// MARK: - Tab Bar Container

/// Container that manages tab selection and navigation
struct TabBarContainer: View {
    @Binding var selectedIndex: Int
    @State private var selectedTab: MainShellPhase = .catalog
    
    @EnvironmentObject private var controller: SessionController
    
    var body: some View {
        TabBar(selectedIndex: $selectedIndex)
            .onChange(of: selectedIndex) { newIndex in
                switch newIndex {
                case 0: selectedTab = .catalog
                case 1: selectedTab = .library
                case 2: selectedTab = .sessions
                case 3: selectedTab = .profile
                default: break
                }
            }
    }
}
