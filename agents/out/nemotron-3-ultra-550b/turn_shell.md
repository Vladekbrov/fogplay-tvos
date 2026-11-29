=== FILE: FogPlayTV/Views/MainMenuView.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/CatalogScreen.swift ===
import SwiftUI

/// Catalog screen — "Игры" tab.
/// Shows a 6-column grid of game cards with explicit loading / error / empty states.
/// NavigationDestination for GameScreen is placed INSIDE the NavigationStack.
public struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.games.isEmpty && !hasLoaded {
                LoadingView("Загрузка каталога…")
            } else if let error = controller.errorText, controller.games.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.loadGames()
                }
            } else if controller.games.isEmpty {
                EmptyView(
                    systemImage: "square.grid.2x2",
                    title: "Каталог пуст",
                    subtitle: "Игры не найдены. Попробуйте обновить.",
                    actionLabel: "Обновить",
                    action: { controller.loadGames() }
                )
            } else {
                gameGrid
            }
        }
        .navigationTitle("Игры")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.loadGames()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .onAppear {
            if !hasLoaded {
                controller.loadGames()
                hasLoaded = true
            }
        }
    }

    // MARK: - Game Grid
    private var gameGrid: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.lg) {
                ForEach(controller.games) { game in
                    NavigationLink(value: game) {
                        GameCardView(game)
                    }
                    .buttonStyle(.card)
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationDestination(for: FogplayGame.self) { game in
            GameScreen(game: game)
        }
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: Theme.minFocusWidth), spacing: Theme.Spacing.lg), count: 6)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/LibraryScreen.swift ===
import SwiftUI

/// Library screen — "Я играл" tab.
/// Shows user's library games with status text from controller.
/// Loads via controller.loadLibrary() on appear.
public struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.libraryGames.isEmpty && !hasLoaded {
                LoadingView("Загрузка библиотеки…")
            } else if let error = controller.errorText, controller.libraryGames.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.loadLibrary()
                }
            } else if controller.libraryGames.isEmpty {
                EmptyView(
                    systemImage: "gamecontroller",
                    title: "Библиотека пуста",
                    subtitle: "Здесь появятся игры, в которые вы играли.",
                    actionLabel: "Обновить",
                    action: { controller.loadLibrary() }
                )
            } else {
                libraryGrid
            }
        }
        .navigationTitle("Я играл")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if !controller.libraryStatusText.isEmpty {
                    Text(controller.libraryStatusText)
                        .font(Theme.Font.caption1)
                        .foregroundStyle(Theme.Color.contentTertiary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.loadLibrary()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .onAppear {
            if !hasLoaded {
                controller.loadLibrary()
                hasLoaded = true
            }
        }
    }

    // MARK: - Library Grid
    private var libraryGrid: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.lg) {
                ForEach(controller.libraryGames) { game in
                    NavigationLink(value: game) {
                        GameCardView(game, isInLibrary: true)
                    }
                    .buttonStyle(.card)
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationDestination(for: FogplayGame.self) { game in
            GameScreen(game: game)
        }
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: Theme.minFocusWidth), spacing: Theme.Spacing.lg), count: 6)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/GameCardView.swift ===
import SwiftUI

/// Game card used in Catalog and Library grids.
/// 16:9 poster via AsyncImage, badges as material circles over the image,
/// name on TWO lines (fixed height block), price "от N ₽/час".
/// Uses .buttonStyle(.card) for native tvOS focus behaviour.
public struct GameCardView: View {
    private let game: FogplayGame
    private let isInLibrary: Bool

    @FocusState private var focused: Bool

    public init(_ game: FogplayGame, isInLibrary: Bool = false) {
        self.game = game
        self.isInLibrary = isInLibrary
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Poster with badges overlay
            ZStack(alignment: .topLeading) {
                AsyncImage(url: posterURL) { phase in
                    switch phase {
                    case .empty:
                        Rectangle()
                            .fill(Theme.Color.backgroundSecondary)
                            .overlay {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(Theme.Color.brand)
                                    .scaleEffect(1.2)
                            }
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(Theme.AspectRatio.banner, contentMode: .fill)
                    case .failure:
                        Rectangle()
                            .fill(Theme.Color.backgroundSecondary)
                            .overlay {
                                Image(systemName: "photo.fill")
                                    .font(.system(size: 48))
                                    .foregroundStyle(Theme.Color.contentTertiary)
                            }
                    @unknown default:
                        Rectangle().fill(Theme.Color.backgroundSecondary)
                    }
                }
                .clipped()
                .aspectRatio(Theme.AspectRatio.banner, contentMode: .fit)

                // Badges overlay (material circles)
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        if game.savesOnline == "1" {
                            BadgeCircle(systemImage: "icloud.fill")
                        }
                        if game.gamepad == "1" {
                            BadgeCircle(systemImage: "gamecontroller.fill")
                        }
                    }
                    Spacer()
                }
                .padding(Theme.Spacing.sm)
            }

            // Info block — fixed height to guarantee two-line name
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(game.name)
                    .font(Theme.Font.headline)
                    .foregroundStyle(Theme.Color.contentPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(height: 2 * (UIFont.preferredFont(forTextStyle: .headline).lineHeight + 2), alignment: .top)

                if let price = game.minPrice {
                    Text(price == 0 ? "Бесплатно" : "от \(Int(price)) ₽/час")
                        .font(Theme.Font.callout)
                        .foregroundStyle(price == 0 ? Theme.Color.success : Theme.Color.contentSecondary)
                } else {
                    Text("Цена не указана")
                        .font(Theme.Font.callout)
                        .foregroundStyle(Theme.Color.contentTertiary)
                }
            }
            .padding(Theme.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [Color.clear, Theme.Color.backgroundPrimary.opacity(0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .background(Theme.Color.backgroundSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.lg)
                .stroke(Theme.Color.contentTertiary.opacity(0.2), lineWidth: 1)
        )
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
        .frame(
            minWidth: Theme.minFocusWidth,
            minHeight: Theme.minFocusWidth / Theme.AspectRatio.banner + 100
        )
        .accessibilityLabel("\(game.name)\(isInLibrary ? ", в библиотеке" : "")")
        .accessibilityAddTraits(isInLibrary ? .isSelected : [])
    }

    private var posterURL: URL? {
        guard let first = game.images.first else { return nil }
        if first.hasPrefix("http") { return URL(string: first) }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)\(first)")
    }
}

// MARK: - Badge Circle
private struct BadgeCircle: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(Theme.Font.callout)
            .foregroundStyle(Theme.Color.contentPrimary)
            .frame(width: 32, height: 32)
            .background(
                Circle()
                    .fill(Theme.Color.glassRegular)
            )
            .overlay(
                Circle()
                    .stroke(Theme.Color.contentTertiary.opacity(0.3), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
    }
}
=== END ===