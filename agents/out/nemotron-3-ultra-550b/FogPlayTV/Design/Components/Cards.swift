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
