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
