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
