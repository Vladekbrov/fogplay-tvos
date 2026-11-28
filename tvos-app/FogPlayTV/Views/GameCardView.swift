import SwiftUI
import FogPlayCore

/// Карточка игры как на сайте: обложка со значками поверх (только если игра
/// реально поддерживает сейвы/геймпад), ниже — название и цена.
/// Нажатие открывает экран выбора компьютера.
struct GameCardView: View {
    let game: FogplayGame
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                cover
                Text(game.name)
                    .font(Design.cardTitle)
                    .fontWeight(.semibold)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                Text(priceLabel)
                    .font(Design.cardSubtitle)
                    .foregroundStyle(.secondary)
            }
            .padding(8)
        }
        .buttonStyle(.card)
    }

    private var priceLabel: String {
        guard let price = game.minPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "от \(text) ₽/час"
    }

    private var cover: some View {
        ZStack(alignment: .topTrailing) {
            image
            badges
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Design.radiusCard, style: .continuous))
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
            Rectangle().fill(Color.gray.opacity(0.25))
            Image(systemName: "photo")
                .font(Design.cardSubtitle)
                .foregroundStyle(.secondary)
        }
    }

    private var badges: some View {
        VStack(spacing: 5) {
            if game.savesOnline == "1" {
                badge(icon: "icloud.fill", tint: .green)
            }
            if game.gamepad == "1" {
                badge(icon: "gamecontroller.fill", tint: .white)
            }
        }
        .padding(6)
    }

    private func badge(icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(Design.badge)
            .foregroundStyle(tint)
            .padding(7)
            .glassBadge()
    }
}