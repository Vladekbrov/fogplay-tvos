
import SwiftUI

/// A card representing a game in the catalog or library.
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
                }
                Text(game.name)
                    .font(Theme.body)
                    .foregroundColor(.white)
                if let metacritic = game.metacriticScore {
                    Text("Metacritic: \(metacritic)")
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

/// A card representing a computer server for streaming.
struct ServerCard: View {
    let computer: FogplayComputer
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Text(computer.name)
                    .font(Theme.body)
                    .foregroundColor(.white)
                Text("Пинг: \(computer.bestPing ?? "Неизвестно") мс")
                    .font(Theme.caption)
                    .foregroundColor(Theme.secondaryText)
                if let price = computer.displayPrice {
                    Text("Цена: \(price, specifier: "%.2f") ₽")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
            }
            .frame(width: 300, height: 150)
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(isSelected ? Theme.accent : Theme.background)
                    .shadow(radius: 5)
            )
        }
        .buttonStyle(.card)
    }
}
