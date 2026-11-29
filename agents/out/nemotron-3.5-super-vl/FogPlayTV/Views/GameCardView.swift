import SwiftUI

/// Game card: 16:9 poster, material badges over the image, two-line title,
/// price "от N ₽/час". Minimum focus target 250×150 pt.
struct GameCardView: View {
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
                ZStack(alignment: .bottomTrailing) {
                    posterImage

                    HStack(spacing: Theme.smallSpacing / 2) {
                        if game.savesOnline == "1" {
                            BadgeCircle(
                                icon: "icloud.and.arrow.down",
                                accessibilityLabel: "Облачные сохранения"
                            )
                        }
                        if game.gamepad == "1" {
                            BadgeCircle(
                                icon: "gamecontroller",
                                accessibilityLabel: "Поддержка геймпада"
                            )
                        }
                    }
                    .padding(Theme.smallSpacing)
                }
                .aspectRatio(16 / 9, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))

                Text(game.name)
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(2)
                    // Reserve enough vertical space for two lines so SwiftUI
                    // does not truncate to one line with "…".
                    .frame(minHeight: Theme.minFocusHeight * 0.8)

                if let price = game.minPrice {
                    Text("от \(price, specifier: "%.0f") ₽/час")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }

    @ViewBuilder
    private var posterImage: some View {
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
            } else {
                Rectangle().fill(Theme.cardSurface)
            }
        }
    }
}

/// Material circle badge placed over a poster image.
/// State is conveyed by icon + accessibility label, never colour alone.
private struct BadgeCircle: View {
    let icon: String
    let accessibilityLabel: String

    var body: some View {
        Image(systemName: icon)
            .font(Theme.bodyFont)
            .foregroundStyle(Theme.primaryText)
            .padding(Theme.smallSpacing / 2)
            .background(.ultraThinMaterial)
            .clipShape(Circle())
            .accessibilityLabel(Text(accessibilityLabel))
    }
}
