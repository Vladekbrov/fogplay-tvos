import SwiftUI

/// Top tab bar with rounded pill background, 4 sections.
/// Uses native tab bar semantics but custom-styled for brand.
public struct TabBar: View {
    public enum Tab: String, CaseIterable, Identifiable {
        case catalog = "Игры"
        case library = "Я играл"
        case computers = "Компьютеры"
        case profile = "Профиль"

        public var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .catalog: return "square.grid.2x2.fill"
            case .library: return "gamecontroller.fill"
            case .computers: return "server.rack"
            case .profile: return "person.fill"
            }
        }
    }

    @Binding private var selection: Tab
    private let namespace: Namespace.ID

    public init(selection: Binding<Tab>, namespace: Namespace.ID) {
        self._selection = selection
        self.namespace = namespace
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { tab in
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
    let tab: TabBar.Tab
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

// MARK: - Main Shell Container
/// Root container that holds the tab bar and the selected tab's NavigationStack.
public struct MainShell: View {
    @EnvironmentObject private var controller: SessionController
    @Namespace private var tabNamespace
    @State private var selection: TabBar.Tab = .catalog

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Tab Bar
            TabBar(selection: $selection, namespace: tabNamespace)

            // Content
            TabView(selection: $selection) {
                NavigationStack {
                    CatalogScreen()
                }
                .tag(TabBar.Tab.catalog)

                NavigationStack {
                    LibraryScreen()
                }
                .tag(TabBar.Tab.library)

                NavigationStack {
                    ComputersScreen()
                }
                .tag(TabBar.Tab.computers)

                NavigationStack {
                    ProfileScreen()
                }
                .tag(TabBar.Tab.profile)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .background {
            AppBackground()
        }
    }
}
