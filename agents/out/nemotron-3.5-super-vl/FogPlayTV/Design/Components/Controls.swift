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
