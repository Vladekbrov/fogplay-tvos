import SwiftUI

/// Root shell view for the authenticated app.
/// Contains a top pill-shaped tab bar with 4 sections and a TabView for content.
/// Selected tab is persisted in UserDefaults.
/// Background applied via `.background { AppBackground() }` — never a ZStack.
public struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @Namespace private var tabNamespace

    @AppStorage("selectedTab") private var storedTab: String = Tab.catalog.rawValue
    @State private var selection: Tab

    public init() {
        _selection = State(initialValue: Tab(rawValue: UserDefaults.standard.string(forKey: "selectedTab") ?? "") ?? .catalog)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Tab Bar
            TabBar(selection: $selection, namespace: tabNamespace)
                .onChange(of: selection) { _, newValue in
                    storedTab = newValue.rawValue
                }

            // Content
            TabView(selection: $selection) {
                NavigationStack {
                    CatalogScreen()
                }
                .tag(Tab.catalog)

                NavigationStack {
                    LibraryScreen()
                }
                .tag(Tab.library)

                NavigationStack {
                    ComputersScreen()
                }
                .tag(Tab.computers)

                NavigationStack {
                    ProfileScreen()
                }
                .tag(Tab.profile)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
    }

    // MARK: - Tab Enum
    private enum Tab: String, CaseIterable, Identifiable {
        case catalog = "Игры"
        case library = "Я играл"
        case computers = "Компьютеры"
        case profile = "Профиль"

        var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .catalog: return "square.grid.2x2.fill"
            case .library: return "gamecontroller.fill"
            case .computers: return "server.rack"
            case .profile: return "person.fill"
            }
        }
    }
}

// MARK: - Tab Bar
private struct TabBar: View {
    @Binding var selection: MainMenuView.Tab
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainMenuView.Tab.allCases) { tab in
                TabButton(
                    tab: tab,
                    isSelected: selection == tab,
                    namespace: namespace
                ) {
                    withAnimation(.easeOut(duration: Theme.Animation.normal)) {
                        selection = tab
                    }
                }
            }
        }
        .padding(Theme.Spacing.sm)
        .background(
            Capsule()
                .fill(Theme.Color.backgroundSecondary)
                .overlay(
                    Capsule()
                        .stroke(Theme.Color.contentTertiary.opacity(0.2), lineWidth: 1)
                )
                .shadow(
                    color: Theme.Color.brand.opacity(0.15),
                    radius: Theme.Shadow.cardRadius,
                    y: Theme.Shadow.cardY
                )
        )
        .padding(.horizontal, Theme.safeInset)
        .padding(.top, Theme.Spacing.md)
    }
}

// MARK: - Tab Button
private struct TabButton: View {
    let tab: MainMenuView.Tab
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Spacing.xs) {
                Image(systemName: tab.systemImage)
                    .font(Theme.Font.title2)
                    .frame(height: 28)

                Text(tab.rawValue)
                    .font(Theme.Font.callout)
                    .fontWeight(.medium)
            }
            .foregroundStyle(isSelected ? Theme.Color.brand : Theme.Color.contentSecondary)
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.md)
            .frame(minWidth: 180, minHeight: 80)
            .contentShape(Rectangle())
            .background {
                if isSelected {
                    Capsule()
                        .fill(Theme.Color.brand.opacity(0.15))
                        .matchedGeometryEffect(id: "tabSelection", in: namespace)
                        .overlay(
                            Capsule()
                                .stroke(Theme.Color.brand.opacity(0.5), lineWidth: 1.5)
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
        .animation(.easeOut(duration: Theme.Animation.fast), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
