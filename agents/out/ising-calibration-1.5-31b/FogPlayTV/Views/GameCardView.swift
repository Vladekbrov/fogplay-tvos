
import SwiftUI

/// A card representing a game, used in the catalog and library screens.
struct GameCard: View {
    let game: FogplayGame
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                if let imageUrl = game.images.first,
                   let url = URL(string: imageUrl, relativeTo: FogPlayHost.fogplay.baseURL) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.gray
                    }
                    .frame(height: 150)
                    .clipped()
                    .overlay(alignment: .topTrailing) {
                        HStack {
                            if game.savesOnline == "1" {
                                Image(systemName: "cloud")
                                    .padding(5)
                                    .background(Circle().fill(Theme.accent))
                                    .foregroundColor(.white)
                            }
                            if game.gamepad == "1" {
                                Image(systemName: "gamecontroller")
                                    .padding(5)
                                    .background(Circle().fill(Theme.accent))
                                    .foregroundColor(.white)
                            }
                        }
                        .padding(5)
                    }
                }
                Text(game.name)
                    .font(Theme.body)
                    .foregroundColor(.white)
                    .lineLimit(2)
                if let minPrice = game.minPrice {
                    Text("от \(minPrice, specifier: "%.2f") ₽/час")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
            }
            .frame(width: 300, height: 250)
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(Theme.background)
                    .shadow(radius: 5)
            )
        }
        .buttonStyle(.card)
    }
}
