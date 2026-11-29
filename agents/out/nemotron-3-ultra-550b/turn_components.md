=== FILE: FogPlayTV/Design/Components/ScreenState.swift ===
import SwiftUI

// MARK: - Loading View
/// Full-screen loading indicator with optional message.
public struct LoadingView: View {
    private let message: String?

    public init(_ message: String? = nil) {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(1.5)
                .tint(Theme.Color.brand)

            if let message {
                Text(message)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Spacing.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Error View
/// Full-screen error state with retry action.
/// Never relies on colour alone – includes icon, text, and button.
public struct ErrorView: View {
    private let message: String
    private let retryAction: () -> Void
    private let retryLabel: String

    public init(
        _ message: String,
        retryLabel: String = "Повторить",
        retryAction: @escaping () -> Void
    ) {
        self.message = message
        self.retryLabel = retryLabel
        self.retryAction = retryAction
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64, weight: .regular))
                .foregroundStyle(Theme.Color.warning)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.sm) {
                Text("Ошибка")
                    .font(Theme.Font.title2)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Text(message)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Spacing.xl)
            }

            Button(retryLabel, action: retryAction)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Empty View
/// Full-screen empty state with icon, title, subtitle, and optional action.
public struct EmptyView: View {
    private let systemImage: String
    private let title: String
    private let subtitle: String?
    private let actionLabel: String?
    private let action: (() -> Void)?

    public init(
        systemImage: String,
        title: String,
        subtitle: String? = nil,
        actionLabel: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.actionLabel = actionLabel
        self.action = action
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Image(systemName: systemImage)
                .font(.system(size: 72, weight: .regular))
                .foregroundStyle(Theme.Color.contentTertiary)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.sm) {
                Text(title)
                    .font(Theme.Font.title2)
                    .foregroundStyle(Theme.Color.contentPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Color.contentSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Spacing.xl)
                }
            }

            if let actionLabel, let action {
                Button(actionLabel, action: action)
                    .fogPrimaryButtonStyle()
                    .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Inline Variants (for embedding inside other views)
public struct InlineLoadingView: View {
    private let message: String?

    public init(_ message: String? = nil) {
        self.message = message
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Theme.Color.brand)

            if let message {
                Text(message)
                    .font(Theme.Font.callout)
                    .foregroundStyle(Theme.Color.contentSecondary)
            }
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }
}

public struct InlineErrorView: View {
    private let message: String
    private let retryAction: () -> Void

    public init(_ message: String, retryAction: @escaping () -> Void) {
        self.message = message
        self.retryAction = retryAction
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(Theme.Font.title2)
                .foregroundStyle(Theme.Color.warning)
                .accessibilityHidden(true)

            Text(message)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Color.contentPrimary)
                .multilineTextAlignment(.leading)

            Spacer()

            Button("Повторить", action: retryAction)
                .fogSecondaryButtonStyle()
                .controlSize(.regular)
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/Controls.swift ===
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
=== END ===

=== FILE: FogPlayTV/Design/Components/Cards.swift ===
import SwiftUI

// MARK: - Game Card
/// Standard game poster card used in Catalog and Library.
/// Minimum focus target 250×150 pt, shows focus ring + scale.
public struct GameCard: View {
    private let game: FogplayGame
    private let isInLibrary: Bool
    private let action: () -> Void

    @FocusState private var focused: Bool

    public init(
        _ game: FogplayGame,
        isInLibrary: Bool = false,
        action: @escaping () -> Void
    ) {
        self.game = game
        self.isInLibrary = isInLibrary
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                // Poster image
                AsyncImage(url: posterURL) { phase in
                    switch phase {
                    case .empty:
                        Rectangle()
                            .fill(Theme.Color.backgroundSecondary)
                            .overlay {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(Theme.Color.brand)
                            }
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(Theme.AspectRatio.poster, contentMode: .fill)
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
                .aspectRatio(Theme.AspectRatio.poster, contentMode: .fit)

                // Info overlay
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(game.name)
                        .font(Theme.Font.headline)
                        .foregroundStyle(Theme.Color.contentPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: Theme.Spacing.sm) {
                        if let score = game.metacriticScore {
                            Tag(.custom("\(score)", systemImage: "star.fill", color: .yellow))
                        }
                        if game.gamepad == "1" {
                            Tag(.gamepad)
                        }
                        if game.savesOnline == "1" {
                            Tag(.cloudSave)
                        }
                    }

                    if let price = game.minPrice, price > 0 {
                        Tag(.price(price))
                    } else if let price = game.minPrice, price == 0 {
                        Tag(.custom("Бесплатно", systemImage: "gift.fill", color: Theme.Color.success))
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
        }
        .buttonStyle(.card)
        .focused($focused)
        .frame(
            minWidth: Theme.minFocusWidth,
            minHeight: Theme.minFocusWidth / Theme.AspectRatio.poster + 120
        )
        .fogFocusEffect(isFocused: focused)
        .accessibilityLabel("\(game.name)\(isInLibrary ? ", в библиотеке" : "")")
        .accessibilityAddTraits(isInLibrary ? .isSelected : [])
    }

    private var posterURL: URL? {
        guard let first = game.images.first else { return nil }
        if first.hasPrefix("http") { return URL(string: first) }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)\(first)")
    }
}

// MARK: - Auto-Pick Card
/// Card for auto-pick server candidates (min price / optimum / max power).
public struct AutoPickCard: View {
    public enum Tier: String, CaseIterable {
        case minPrice = "Минимальная цена"
        case optimum = "Оптимально"
        case maxPower = "Макс. мощность"

        var systemImage: String {
            switch self {
            case .minPrice: return "tag.fill"
            case .optimum: return "star.circle.fill"
            case .maxPower: return "bolt.fill"
            }
        }

        var color: Color {
            switch self {
            case .minPrice: return Theme.Color.success
            case .optimum: return Theme.Color.brand
            case .maxPower: return Theme.Color.warning
            }
        }
    }

    private let tier: Tier
    private let candidates: [AutoCandidate]
    private let game: FogplayGame
    private let steamAccount: Bool
    private let onPick: (AutoCandidate) -> Void

    @FocusState private var focused: Bool

    public init(
        tier: Tier,
        candidates: [AutoCandidate],
        game: FogplayGame,
        steamAccount: Bool,
        onPick: @escaping (AutoCandidate) -> Void
    ) {
        self.tier = tier
        self.candidates = candidates
        self.game = game
        self.steamAccount = steamAccount
        self.onPick = onPick
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Tier header
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: tier.systemImage)
                    .font(Theme.Font.title3)
                    .foregroundStyle(tier.color)
                Text(tier.rawValue)
                    .font(Theme.Font.title3)
                    .foregroundStyle(Theme.Color.contentPrimary)
                Spacer()
                Text("\(candidates.count) вариант\(candidates.count == 1 ? "" : candidates.count < 5 ? "а" : "ов")")
                    .font(Theme.Font.callout)
                    .foregroundStyle(Theme.Color.contentTertiary)
            }

            if candidates.isEmpty {
                Text("Нет доступных серверов")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentTertiary)
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .fogCardBackground()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.md) {
                        ForEach(candidates) { candidate in
                            AutoPickCandidateRow(
                                candidate: candidate,
                                tierColor: tier.color,
                                onTap: { onPick(candidate) }
                            )
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.xs)
                }
            }
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
    }
}

// MARK: - Auto Pick Candidate Row
private struct AutoPickCandidateRow: View {
    let candidate: AutoCandidate
    let tierColor: Color
    let onTap: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack(spacing: Theme.Spacing.sm) {
                    Image(systemName: "server.rack")
                        .font(Theme.Font.title3)
                        .foregroundStyle(tierColor)
                    Text("Сервер #\(candidate.computerId)")
                        .font(Theme.Font.headline)
                        .foregroundStyle(Theme.Color.contentPrimary)
                    Spacer()
                    if let price = candidate.price {
                        Text(price)
                            .font(Theme.Font.headline)
                            .foregroundStyle(Theme.Color.success)
                    }
                }

                Text("Тариф #\(candidate.tariffId)")
                    .font(Theme.Font.callout)
                    .foregroundStyle(Theme.Color.contentSecondary)

                if focused {
                    Text("Нажмите для выбора")
                        .font(Theme.Font.caption1)
                        .foregroundStyle(tierColor)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(Theme.Spacing.md)
            .frame(width: 280, minHeight: 140)
            .background(Theme.Color.backgroundSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .stroke(focused ? tierColor : Theme.Color.contentTertiary.opacity(0.2), lineWidth: focused ? 2 : 1)
            )
        }
        .buttonStyle(.card)
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
    }
}

// MARK: - Server Row (for Computers screen)
/// Detailed server row showing specs, ping, price, and selection button.
public struct ServerRow: View {
    private let computer: FogplayComputer
    private let gameId: Int
    private let isSelected: Bool
    private let onSelect: () -> Void
    private let onStartStream: (Bool) -> Void // steamAccount

    @FocusState private var focused: Bool

    public init(
        _ computer: FogplayComputer,
        gameId: Int,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        onStartStream: @escaping (Bool) -> Void
    ) {
        self.computer = computer
        self.gameId = gameId
        self.isSelected = isSelected
        self.onSelect = onSelect
        self.onStartStream = onStartStream
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            // Specs column
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(computer.name)
                        .font(Theme.Font.title3)
                        .foregroundStyle(Theme.Color.contentPrimary)
                        .lineLimit(1)

                    if computer.needSteamAccount {
                        Tag(.custom("Свой Steam", systemImage: "steam", color: Theme.Color.info))
                    }
                    if !computer.isCompatibleVersion {
                        Tag(.custom("Версия?", systemImage: "exclamationmark.triangle", color: Theme.Color.warning))
                    }
                }

                HStack(spacing: Theme.Spacing.md) {
                    if let cpu = computer.cpu {
                        Label(cpu, systemImage: "cpu")
                    }
                    if let gpu = computer.gpu {
                        Label(gpu, systemImage: "display")
                    }
                }
                .font(Theme.Font.callout)
                .foregroundStyle(Theme.Color.contentSecondary)

                HStack(spacing: Theme.Spacing.md) {
                    if computer.supportsSaves(gameId: gameId) {
                        Tag(.cloudSave)
                    }
                    Tag(.gamepad)
                }

                if let ping = computer.bestPing, ping != 32767 {
                    HStack(spacing: Theme.Spacing.xs) {
                        Image(systemName: "network")
                            .font(Theme.Font.caption1)
                        Text("\(ping) мс")
                            .font(Theme.Font.callout.monospacedDigit())
                    }
                    .foregroundStyle(pingColor(ping))
                }
            }
            .frame(minWidth: 400, alignment: .leading)

            Spacer()

            // Price column
            VStack(alignment: .trailing, spacing: Theme.Spacing.sm) {
                if let price = computer.displayPrice {
                    Text(String(format: "%.0f ₽/ч", price))
                        .font(Theme.Font.title2.monospacedDigit())
                        .foregroundStyle(Theme.Color.contentPrimary)
                } else {
                    Text("—")
                        .font(Theme.Font.title2)
                        .foregroundStyle(Theme.Color.contentTertiary)
                }

                if isSelected {
                    Text("Выбран")
                        .font(Theme.Font.caption1)
                        .foregroundStyle(Theme.Color.brand)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(
                            Capsule().fill(Theme.Color.brand.opacity(0.15))
                        )
                }
            }
            .frame(width: 160)

            // Action column
            VStack(spacing: Theme.Spacing.sm) {
                if !isSelected {
                    Button("Выбрать", action: onSelect)
                        .fogSecondaryButtonStyle()
                        .controlSize(.large)
                        .frame(minWidth: 160)
                }

                if isSelected {
                    Divider()
                        .frame(width: 160)

                    HStack(spacing: Theme.Spacing.sm) {
                        Button("Свой Steam") { onStartStream(true) }
                            .fogPrimaryButtonStyle()
                            .controlSize(.regular)
                            .frame(minWidth: 140)

                        Button("Без Steam") { onStartStream(false) }
                            .fogSecondaryButtonStyle()
                            .controlSize(.regular)
                            .frame(minWidth: 140)
                    }
                }
            }
            .frame(width: 320)
        }
        .padding(Theme.Spacing.lg)
        .background(
            isSelected
            ? Theme.Color.brand.opacity(0.08)
            : Theme.Color.backgroundSecondary
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.lg)
                .stroke(
                    isSelected ? Theme.Color.brand.opacity(0.5) : Theme.Color.contentTertiary.opacity(0.2),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
        .animation(.easeOut(duration: Theme.Animation.fast), value: isSelected)
    }

    private func pingColor(_ ping: Int) -> Color {
        switch ping {
        case ..<50: return Theme.Color.success
        case 50..<100: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }
}

// MARK: - Active Session Row
/// Row for active sessions list (Computers tab).
public struct ActiveSessionRow: View {
    private let session: FogplaySession
    private let onRelease: () -> Void

    @FocusState private var focused: Bool

    public init(_ session: FogplaySession, onRelease: @escaping () -> Void) {
        self.session = session
        self.onRelease = onRelease
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            Image(systemName: "desktopcomputer")
                .font(.system(size: 48))
                .foregroundStyle(Theme.Color.brand)
                .frame(width: 80)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Активная сессия")
                    .font(Theme.Font.headline)
                    .foregroundStyle(Theme.Color.contentPrimary)

                if let name = session.computerName {
                    Text(name)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Color.contentSecondary)
                }

                Text("Хеш: \(session.hash.prefix(8))…")
                    .font(Theme.Font.caption1.monospaced())
                    .foregroundStyle(Theme.Color.contentTertiary)
            }

            Spacer()

            Button("Завершить", systemImage: "xmark.circle.fill", action: onRelease)
                .fogSecondaryButtonStyle()
                .controlSize(.large)
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
    }
}
=== END ===

=== FILE: FogPlayTV/Design/Components/TabBar.swift ===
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
=== END ===