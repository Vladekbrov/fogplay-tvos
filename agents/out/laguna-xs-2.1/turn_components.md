=== FILE: FogPlayTV/Design/Components/ScreenState.swift ===
import SwiftUI

/// Shared screen state components for loading, error, and empty states.
struct ScreenState<Content: View>: View {
    let state: LoadState
    let retryAction: () -> Void
    let content: Content
    
    init(
        state: LoadState,
        retryAction: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.state = state
        self.retryAction = retryAction
        self.content = content()
    }
    
    var body: some View {
        switch state {
        case .loading:
            ProgressView("Загрузка...")
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
        case .error(let message):
            VStack(spacing: Theme.padding) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.mtsRed)
                
                Text(message)
                    .font(.title3)
                    .foregroundColor(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                RetryButton(action: retryAction)
            }
            .padding()
            
        case .empty(let message):
            VStack(spacing: Theme.padding) {
                Image(systemName: "container.badge.questionmark")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.textSecondary)
                
                Text(message)
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding()
            
        case .success:
            content
        }
    }
}

enum LoadState {
    case loading
    case error(String)
    case empty(String)
    case success
}

/// Standard retry button with focus state
struct RetryButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text("Повторить")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(.vertical, 12)
                .padding(.horizontal, 32)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Theme.mtsRed)
                )
        }
        .buttonStyle(RetryButtonStyle())
    }
}

struct RetryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Loading View
struct LoadingView: View {
    let message: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                .scaleEffect(2.0)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
        }
        .padding()
    }
}

// MARK: - Error View
struct ErrorView: View {
    let message: String
    let retryAction: () -> Void
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(Theme.mtsRed)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            RetryButton(action: retryAction)
        }
        .padding()
    }
}

// MARK: - Empty State View
struct EmptyStateView: View {
    let message: String
    let systemImage: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: systemImage)
                .font(.system(size: 60))
                .foregroundColor(Theme.textSecondary)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding()
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/Controls.swift ===
import SwiftUI

// MARK: - Standard Button

/// Standard tvOS button with focus state
struct AppButton: View {
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(.vertical, 14)
                .padding(.horizontal, 40)
        }
        .buttonStyle(AppButtonStyle())
    }
}

struct AppButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Theme.mtsRed)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Glass Button (tvOS 26+ with fallback)

/// Glass button style for functional controls
struct GlassButton<Content: View>: View {
    let action: () -> Void
    let content: Content
    
    init(action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.action = action
        self.content = content()
    }
    
    var body: some View {
        Button(action: action) {
            content
        }
        #if tvOS26
        if #available(tvOS 26, *) {
            Button(action: action) {
                content
            }
            .buttonStyle(.glass)
        } else {
            Button(action: action) {
                content
            }
            .buttonStyle(FallbackGlassButtonStyle())
        }
        #else
        Button(action: action) {
            content
        }
        .buttonStyle(FallbackGlassButtonStyle())
        #endif
    }
}

struct FallbackGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: Color.black.opacity(0.3),
                radius: 10,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Toggle Button

/// On/off toggle button with clear state indication
struct ToggleButton: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.title3)
                
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isOn ? Theme.mtsRed : Theme.textSecondary)
            })
        }
        .buttonStyle(ToggleButtonStyle(isOn: isOn))
    }
}

struct ToggleButtonStyle: ButtonStyle {
    let isOn: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Theme.padding)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(isOn ? Theme.mtsRed.opacity(0.3) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                            .stroke(isOn ? Theme.mtsRed : Color.clear, lineWidth: 2)
                    )
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Filter Chip

/// Filter chip for ComputerFilter selection
struct FilterChip: View {
    let filter: ComputerFilter
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(filter.label)
                .font(.caption)
                .foregroundColor(isSelected ? .white : Theme.textPrimary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(isSelected ? Theme.mtsRed : Color.white.opacity(0.1))
                )
        }
        .buttonStyle(FilterChipStyle(isSelected: isSelected))
    }
}

struct FilterChipStyle: ButtonStyle {
    let isSelected: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? 1.1 : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Icon Button

/// Small icon button for secondary actions
struct IconButton: View {
    let systemImage: String
    let action: () -> Void
    let label: String?
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 24))
                
                if let label = label {
                    Text(label)
                        .font(.caption2)
                        .foregroundColor(Theme.textSecondary)
                }
            }
        }
        .buttonStyle(IconButtonStyle())
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Card Button

/// Card-style button for game cards and similar
struct CardButton<Content: View>: View {
    let action: () -> Void
    let content: Content
    
    init(action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.action = action
        self.content = content()
    }
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(CardButtonStyle())
    }
}

struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: Color.black.opacity(0.5),
                radius: 10,
                x: 0,
                y: 0
            )
            .focusEffect()
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/Cards.swift ===
import SwiftUI

// MARK: - Game Card

/// Game card for catalog and library views
struct GameCard: View {
    let game: FogplayGame
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Game image or placeholder
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                }
                .frame(height: 120)
                .clipped()
                .cornerRadius(Theme.cardCornerRadius)
                
                // Game info
                VStack(alignment: .leading, spacing: 4) {
                    Text(game.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                    
                    if let price = game.minPrice {
                        Text("От \(String(format: "%.0f", price)) ₽")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                    
                    // Metacritic score
                    if let score = game.metacriticScore {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundColor(.yellow)
                            
                            Text("\(score)")
                                .font(.caption2)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                }
                .padding(.top, 4)
            }
            .padding()
        }
    }
    
    private var imageURL: URL? {
        guard let firstImage = game.images.first else { return nil }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)/\(firstImage)")
    }
}

// MARK: - Auto-Pick Card

/// Card for auto-pick candidate selection
struct AutoPickCard: View {
    let candidate: AutoCandidate
    let price: String
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Server info
                VStack(alignment: .leading, spacing: 4) {
                    Text("Сервер")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                    
                    Text("ID: \(candidate.id)")
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                }
                
                // Price
                if let priceText = price {
                    Text(priceText)
                        .font(.title3)
                        .foregroundColor(Theme.mtsRed)
                }
                
                // Tariff
                Text("Тариф ID: \(candidate.tariffId)")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Server Row

/// Server row for active sessions
struct ServerRow: View {
    let computer: FogplayComputer
    let session: FogplaySession?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Status indicator
                Circle()
                    .fill(computerStatusColor)
                    .frame(width: 12, height: 12)
                
                // Computer info
                VStack(alignment: .leading, spacing: 4) {
                    Text(computer.name)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(cpuGpuInfo)
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                // Price
                if let price = computer.displayPrice {
                    Text("\(String(format: "%.0f", price)) ₽")
                        .font(.title3)
                        .foregroundColor(Theme.mtsRed)
                }
                
                // Session indicator
                if let session = session {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                }
            }
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .buttonStyle(ServerRowStyle())
    }
    
    private var computerStatusColor: Color {
        if let ping = computer.bestPing {
            if ping == 32767 {
                return .red // Dead server
            } else if ping < 100 {
                return .green // Good
            } else {
                return .orange // Warning
            }
        }
        return .gray // Unknown
    }
    
    private var cpuGpuInfo: String {
        let parts = [computer.cpu, computer.gpu].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " • ")
    }
}

struct ServerRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Metrics Card

/// Metrics display card for streaming
struct MetricsCard: View {
    let metrics: StreamMetrics
    
    var body: some View {
        VStack(spacing: 12) {
            Text("Метрики потока")
                .font(.headline)
                .foregroundColor(Theme.textPrimary)
            
            HStack(spacing: 30) {
                MetricItem(title: "Ping", value: "\(metrics.ping) мс")
                MetricItem(title: "FPS", value: "\(metrics.fps)")
                MetricItem(title: "Потери", value: "\(metrics.frameDrops)%")
            }
            
            Text("Разрешение: \(metrics.resolution.0)×\(metrics.resolution.1)")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
        }
        .padding(Theme.padding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.05))
        )
    }
}

struct MetricItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)
            
            Text(value)
                .font(.caption)
                .foregroundColor(Theme.textPrimary)
        }
    }
}

// MARK: - Journal Entry Card

/// Journal entry card for uploaded logs
struct JournalEntryCard: View {
    let entry: LogEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.level.description)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(levelColor.opacity(0.3))
                    )
                    .foregroundColor(levelColor)
                
                Spacer()
                
                Text(entry.time, style: .date)
                    .font(.caption2)
                    .foregroundColor(Theme.textSecondary)
            }
            
            Text(entry.message)
                .font(.caption)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(3)
        }
        .padding(Theme.padding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.05))
        )
    }
    
    private var levelColor: Color {
        switch entry.level {
        case .debug: return .blue
        case .info: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

// MARK: - Computer Selection Card

/// Computer selection card for game streaming
struct ComputerSelectionCard: View {
    let computer: FogplayComputer
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(computer.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                    
                    Spacer()
                    
                    if let ping = computer.bestPing {
                        Text("\(ping) мс")
                            .font(.caption)
                            .foregroundColor(pingColor)
                    }
                }
                
                HStack {
                    Text(cpuGpuInfo)
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                    
                    Spacer()
                    
                    if let price = computer.displayPrice {
                        Text("\(String(format: "%.0f", price)) ₽")
                            .font(.title3)
                            .foregroundColor(Theme.mtsRed)
                    }
                }
            }
            .padding()
        }
    }
    
    private var cpuGpuInfo: String {
        let parts = [computer.cpu, computer.gpu].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " • ")
    }
    
    private var pingColor: Color {
        guard let ping = computer.bestPing else { return Theme.textSecondary }
        if ping == 32767 { return .red }
        if ping < 100 { return .green }
        return .orange
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/TabBar.swift ===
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
=== END ===