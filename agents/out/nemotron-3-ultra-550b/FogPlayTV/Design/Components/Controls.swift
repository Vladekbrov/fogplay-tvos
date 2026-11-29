import SwiftUI

// MARK: - Primary Button
/// Primary action button using system glass prominent style on tvOS 26+.
public struct PrimaryButton: View {
    private let title: String
    private let systemImage: String?
    private let action: () -> Void
    private let isDisabled: Bool

    public init(
        _ title: String,
        systemImage: String? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage ?? "")
                .labelStyle(.titleAndIcon)
                .font(Theme.Font.headline)
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
                .contentShape(Rectangle())
        }
        .disabled(isDisabled)
        .fogPrimaryButtonStyle()
        .controlSize(.large)
        .opacity(isDisabled ? 0.5 : 1.0)
    }
}

// MARK: - Secondary Button
/// Secondary action button using system glass style on tvOS 26+.
public struct SecondaryButton: View {
    private let title: String
    private let systemImage: String?
    private let action: () -> Void
    private let isDisabled: Bool

    public init(
        _ title: String,
        systemImage: String? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage ?? "")
                .labelStyle(.titleAndIcon)
                .font(Theme.Font.headline)
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
                .contentShape(Rectangle())
        }
        .disabled(isDisabled)
        .fogSecondaryButtonStyle()
        .controlSize(.large)
        .opacity(isDisabled ? 0.5 : 1.0)
    }
}

// MARK: - Icon Button
/// Circular icon button for toolbars, headers, etc.
public struct IconButton: View {
    private let systemImage: String
    private let label: String // accessibility label
    private let action: () -> Void
    private let isDisabled: Bool
    private let prominent: Bool

    public init(
        systemImage: String,
        label: String,
        prominent: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.prominent = prominent
        self.isDisabled = isDisabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Font.title2)
                .frame(width: 64, height: 64)
                .contentShape(Rectangle())
        }
        .disabled(isDisabled)
        .buttonStyle(prominent ? .borderedProminent : .bordered)
        .controlSize(.large)
        .opacity(isDisabled ? 0.5 : 1.0)
        .accessibilityLabel(label)
    }
}

// MARK: - Filter Chip
/// Selectable chip for filter options (Все / Да / Нет).
/// Shows checkmark when selected, never relies on colour alone.
public struct FilterChip: View {
    private let title: String
    private let isSelected: Bool
    private let action: () -> Void

    @FocusState private var focused: Bool

    public init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.sm) {
                Text(title)
                    .font(Theme.Font.headline)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(Theme.Font.headline)
                        .foregroundStyle(Theme.Color.brand)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.md)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
        .animation(.easeOut(duration: Theme.Animation.fast), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Tag View
/// Non-interactive tag for metadata (gamepad, cloud saves, price, etc.)
public struct Tag: View {
    public enum Kind {
        case gamepad
        case cloudSave
        case price(Double)
        case custom(String, systemImage: String?, color: Color)

        var label: String {
            switch self {
            case .gamepad: return "Геймпад"
            case .cloudSave: return "Облачные сохранения"
            case .price(let value): return value == 0 ? "Бесплатно" : String(format: "%.0f ₽/ч", value)
            case .custom(let text, _, _): return text
            }
        }

        var systemImage: String? {
            switch self {
            case .gamepad: return "gamecontroller.fill"
            case .cloudSave: return "icloud.fill"
            case .price: return "creditcard.fill"
            case .custom(_, let img, _): return img
            }
        }

        var color: Color {
            switch self {
            case .gamepad, .cloudSave: return Theme.Color.contentSecondary
            case .price: return Theme.Color.success
            case .custom(_, _, let color): return color
            }
        }
    }

    private let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            if let systemImage = kind.systemImage {
                Image(systemName: systemImage)
                    .font(Theme.Font.caption1)
            }
            Text(kind.label)
                .font(Theme.Font.caption1)
                .fontWeight(.medium)
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.xs)
        .background(
            Capsule()
                .fill(kind.color.opacity(0.15))
        )
        .overlay(
            Capsule()
                .stroke(kind.color.opacity(0.3), lineWidth: 1)
        )
        .foregroundStyle(kind.color)
    }
}

// MARK: - Segmented Picker (for filter bars)
/// Horizontal segmented control using FilterChip internally.
public struct SegmentedFilterPicker<Selection: Hashable>: View {
    private let options: [(Selection, String)]
    @Binding private var selection: Selection
    private let onChange: (Selection) -> Void

    public init(
        selection: Binding<Selection>,
        options: [(Selection, String)],
        onChange: @escaping (Selection) -> Void = { _ in }
    ) {
        self._selection = selection
        self.options = options
        self.onChange = onChange
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ForEach(options, id: \.0) { value, label in
                FilterChip(label, isSelected: selection == value) {
                    selection = value
                    onChange(value)
                }
            }
        }
    }
}

// MARK: - Text Field (for phone / OTP entry)
/// Large text field suitable for focus-driven entry on tvOS.
public struct LargeTextField: View {
    private let title: String
    private let placeholder: String
    @Binding private var text: String
    private let keyboardType: UIKeyboardType
    private let onSubmit: () -> Void

    @FocusState private var focused: Bool

    public init(
        _ title: String,
        text: Binding<String>,
        placeholder: String = "",
        keyboardType: UIKeyboardType = .default,
        onSubmit: @escaping () -> Void = {}
    ) {
        self.title = title
        self._text = text
        self.placeholder = placeholder
        self.keyboardType = keyboardType
        self.onSubmit = onSubmit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(title)
                .font(Theme.Font.headline)
                .foregroundStyle(Theme.Color.contentPrimary)

            TextField(placeholder, text: $text)
                .font(Theme.Font.title2)
                .foregroundStyle(Theme.Color.contentPrimary)
                .keyboardType(keyboardType)
                .textContentType(.telephoneNumber)
                .focused($focused)
                .onSubmit(onSubmit)
                .padding(Theme.Spacing.lg)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.md)
                        .fill(Theme.Color.backgroundSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.md)
                                .stroke(
                                    focused ? Theme.Color.brand : Theme.Color.contentTertiary,
                                    lineWidth: focused ? 3 : 1
                                )
                        )
                )
                .fogFocusEffect(isFocused: focused)
        }
        .frame(minWidth: 600)
    }
}
