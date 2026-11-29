import SwiftUI
import FogPlayCore

/// Карточка игры — как в Android TV-версии (`card_game.xml`): обложка со
/// значком облачного сохранения в углу, ниже цена, под ней название.
struct GameCardView: View {
    let game: FogplayGame
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                cover
                Text(priceLabel)
                    .font(AT.cardPrice)
                    .foregroundStyle(AT.paper)
                Text(game.name)
                    .font(AT.cardName)
                    .foregroundStyle(AT.paper)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.card)
    }

    private var priceLabel: String {
        guard let price = game.minPrice else { return "" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "от \(text) ₽/час"
    }

    private var cover: some View {
        ZStack(alignment: .topLeading) {
            image
            if game.savesOnline == "1" {
                Image(systemName: "icloud.fill")
                    .font(AT.badge)
                    .foregroundStyle(AT.paper)
                    .padding(8)
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: AT.radiusGame, style: .continuous))
    }

    @ViewBuilder
    private var image: some View {
        if let url = game.images.first.flatMap({ URL(string: $0) }) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(AT.card)
            Image(systemName: "photo")
                .font(.title3)
                .foregroundStyle(AT.textSecondary)
        }
    }
}

private extension AT {
    /// Цена на карточке (14sp в APK).
    static let cardPrice = Font.headline
    /// Название (12sp, 2 строки в APK).
    static let cardName = Font.callout
    /// Значок сохранения.
    static let badge = Font.caption
}
