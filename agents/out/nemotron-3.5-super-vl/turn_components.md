=== FILE: FogPlayTV/Design/Components/ScreenState.swift ===
import SwiftUI

/// Unified loading / error (with retry) / empty state for content screens.
/// State is always conveyed through icon + text + interactive affordance,
/// never through colour alone.
struct ScreenState: View {
    enum Kind {
        case loading
        case error(message: String)
        case empty(title: String, message: String)
    }
    
    let kind: Kind
    let retryAction: (() -> Void)?
    
    var body: some View {
        VStack(spacing: Theme.spacing) {
            switch kind {
            case .loading:
                ProgressView()
                Text("Загрузка…")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                
            case .error(let message):
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.error)
                
                Text("Ошибка загрузки")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text(message)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                
                if let retryAction {
                    PrimaryButton(action: retryAction) {
                        Label("Попробовать ещё раз", systemImage: "arrow.clockwise")
                    }
                    .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
                }
                
            case .empty(let title, let message):
                Image(systemName: "tray.fill")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.tertiaryText)
                
                Text(title)
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text(message)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/Controls.swift ===
import SwiftUI

// MARK: - Focus style

/// Applies the standard tvOS focus treatment: scale + shadow.
/// Every focusable control uses this so focus is visible without relying on colour.
struct FocusableStyle: ViewModifier {
    @Environment(\.isFocused) private var isFocused
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: Color.black.opacity(isFocused ? 0.5 : 0),
                radius: isFocused ? Theme.focusShadowRadius : 0
            )
            .animation(.default, value: isFocused)
    }
}

extension View {
    func focusableStyle() -> some View {
        self.modifier(FocusableStyle())
    }
}

// MARK: - Buttons

/// Primary action button.
/// tvOS 26: Liquid Glass `.glassProminent`.
/// tvOS 17–25: `.borderedProminent` fallback.
struct PrimaryButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    
    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                Button(action: action, label: label)
                    .buttonStyle(.glassProminent)
            } else {
                Button(action: action, label: label)
                    .buttonStyle(.borderedProminent)
            }
        }
        .focusableStyle()
    }
}

/// Secondary action button.
/// tvOS 26: Liquid Glass `.glass`.
/// tvOS 17–25: `.bordered` fallback.
struct SecondaryButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    
    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                Button(action: action, label: label)
                    .buttonStyle(.glass)
            } else {
                Button(action: action, label: label)
                    .buttonStyle(.bordered)
            }
        }
        .focusableStyle()
    }
}

/// Destructive action button.
/// Colour is supported by icon + text label; never used alone.
struct DestructiveButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    
    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                Button(action: action, label: label)
                    .buttonStyle(.glass)
                    .tint(Theme.error)
            } else {
                Button(action: action, label: label)
                    .buttonStyle(.bordered)
                    .tint(Theme.error)
            }
        }
        .focusableStyle()
    }
}

// MARK: - Chips & tags

/// Selectable filter chip.
/// Selected state is shown by background fill + checkmark icon, not colour alone.
struct Chip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.smallSpacing / 2) {
                Text(title)
                    .font(Theme.bodyFont)
                    .foregroundStyle(isSelected ? Theme.primaryText : Theme.secondaryText)
                
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.primaryText)
                }
            }
            .padding(.horizontal, Theme.smallSpacing)
            .padding(.vertical, Theme.smallSpacing / 2)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .fill(isSelected ? Theme.accent : Theme.cardSurface)
            )
        }
        .focusableStyle()
    }
}

/// Non-interactive metadata tag.
struct Tag: View {
    let text: String
    
    var body: some View {
        Text(text)
            .font(Theme.captionFont)
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, Theme.smallSpacing)
            .padding(.vertical, Theme.smallSpacing / 2)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/Cards.swift ===
import SwiftUI

// MARK: - Game card

/// Card representing a catalog game.
/// Minimum focus target 250×150 pt. Focus state via scale + shadow.
struct GameCard: View {
    let game: FogplayGame
    let onSelect: () -> Void
    
    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                makeButton()
                    .buttonStyle(.card)
            } else {
                makeButton()
            }
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
    
    @ViewBuilder
    private func makeButton() -> some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: Theme.smallSpacing) {
                imageView
                
                VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
                    Text(game.name)
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(2)
                    
                    if let price = game.minPrice {
                        Text("\(price, specifier: "%.0f") ₽")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    
                    HStack(spacing: Theme.smallSpacing) {
                        if game.gamepad == "1" {
                            Tag(text: "Геймпад")
                        }
                        if game.savesOnline == "1" {
                            Tag(text: "Облачные сохранения")
                        }
                    }
                }
                .padding(Theme.smallSpacing)
            }
        }
    }
    
    @ViewBuilder
    private var imageView: some View {
        Group {
            if let imageString = game.images.first,
               let url = URL(string: imageString, relativeTo: FogPlayHost.fogplay.baseURL) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Rectangle().fill(Theme.cardSurface)
                }
                .frame(minHeight: Theme.minFocusHeight)
            } else {
                Rectangle().fill(Theme.cardSurface)
                    .frame(minHeight: Theme.minFocusHeight)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }
}

// MARK: - Auto-pick card

/// Card representing one auto-pick candidate (min price / optimum / max power).
struct AutoPickCard: View {
    let category: String
    let candidate: AutoCandidate
    let onSelect: () -> Void
    
    var body: some View {
        Group {
            if #available(tvOS 26, *) {
                makeButton()
                    .buttonStyle(.card)
            } else {
                makeButton()
            }
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
    
    @ViewBuilder
    private func makeButton() -> some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: Theme.smallSpacing) {
                Text(category)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.tertiaryText)
                
                Text(candidate.price ?? "—")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text("Тариф \(candidate.tariffId)")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(Theme.spacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        }
    }
}

// MARK: - Server row

/// Row representing a game computer in the servers / active sessions list.
struct ServerRow: View {
    let computer: FogplayComputer
    let gameId: Int
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: Theme.spacing) {
                VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
                    Text(computer.name)
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)
                    
                    HStack(spacing: Theme.smallSpacing) {
                        Text(computer.cpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                        Text("·")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.tertiaryText)
                        Text(computer.gpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                
                Spacer(minLength: 0)
                
                VStack(alignment: .trailing, spacing: Theme.smallSpacing / 2) {
                    pingView
                    
                    if let price = computer.displayPrice {
                        Text("\(price, specifier: "%.0f") ₽/ч")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    
                    Image(systemName: "chevron.right")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .padding(Theme.spacing)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
    
    @ViewBuilder
    private var pingView: some View {
        if let ping = computer.bestPing, ping != 32767 {
            HStack(spacing: Theme.smallSpacing / 2) {
                Circle()
                    .fill(pingColor(ping))
                    .frame(width: 8, height: 8)
                Text("\(ping) мс")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
            }
        } else {
            Label("Недоступен", systemImage: "exclamationmark.circle")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.error)
        }
    }
    
    private func pingColor(_ ping: Int) -> Color {
        if ping < 50 { return Theme.success }
        if ping < 100 { return Theme.primaryText }
        return Theme.error
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/TabBar.swift ===
import SwiftUI

/// Top pill tab bar for the four main shell sections.
/// Every item has an icon and a text label; active state uses background + colour.
enum Tab: Int, CaseIterable, Identifiable {
    case games, library, computers, profile
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Я играл"
        case .computers: return "Компьютеры"
        case .profile: return "Профиль"
        }
    }
    
    var icon: String {
        switch self {
        case .games: return "gamecontroller"
        case .library: return "clock.fill"
        case .computers: return "desktopcomputer"
        case .profile: return "person.fill"
        }
    }
}

struct TabBar: View {
    @Binding var selected: Tab
    
    var body: some View {
        HStack(spacing: Theme.smallSpacing) {
            ForEach(Tab.allCases) { tab in
                Button(action: { selected = tab }) {
                    VStack(spacing: Theme.smallSpacing / 2) {
                        Image(systemName: tab.icon)
                            .font(Theme.bodyFont)
                        Text(tab.title)
                            .font(Theme.captionFont)
                    }
                    .foregroundStyle(selected == tab ? Theme.primaryText : Theme.tertiaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.smallSpacing)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.cornerRadius)
                            .fill(selected == tab ? Theme.accent : Color.clear)
                    )
                }
                .focusableStyle()
            }
        }
        .padding(Theme.screenPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .fill(Theme.cardSurface)
        )
        .padding(.horizontal, Theme.screenPadding)
    }
}
=== END ===