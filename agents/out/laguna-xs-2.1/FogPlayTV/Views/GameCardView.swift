import SwiftUI

/// Game card view for catalog and library screens.
/// Features 16:9 poster image with badges, multi-line title, and price.
struct GameCardView: View {
    let game: FogplayGame
    
    var body: some View {
        Button(action: {}) {
            VStack(alignment: .leading, spacing: 8) {
                // Poster image with badges overlay
                ZStack(alignment: .topTrailing) {
                    // Main image
                    AsyncImage(url: imageURL) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(height: 120)
                    .clipped()
                    .cornerRadius(Theme.cardCornerRadius)
                    
                    // Badges overlay
                    HStack(spacing: 4) {
                        if game.savesOnline == "1" {
                            BadgeView(systemImage: "cloud.fill", title: "Облако")
                        }
                        if game.gamepad == "1" {
                            BadgeView(systemImage: "gamecontroller", title: "Геймпад")
                        }
                    }
                    .padding(8)
                }
                
                // Game info
                VStack(alignment: .leading, spacing: 4) {
                    // Multi-line title - fixed height to prevent truncation
                    Text(game.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                        .frame(minHeight: 44) // Ensures two lines can display
                    
                    // Price
                    if let price = game.minPrice {
                        Text("от \(String(format: "%.0f", price)) ₽/час")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
            }
            .padding()
        }
        .buttonStyle(.card)
    }
    
    private var imageURL: URL? {
        guard let firstImage = game.images.first else { return nil }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)/\(firstImage)")
    }
}

/// Badge view for game features
struct BadgeView: View {
    let systemImage: String
    let title: String
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.caption2)
            
            Text(title)
                .font(.caption2)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.7))
        )
        .foregroundColor(.white)
    }
}

// MARK: - Preview
struct GameCardView_Previews: PreviewProvider {
    static var previews: some View {
        GameCardView(game: FogplayGame(
            id: 1,
            name: "Пример игры",
            minPrice: 199.0,
            description: "Описание игры",
            images: ["image1.jpg"],
            metacriticScore: 85,
            gamepad: "1",
            savesOnline: "1"
        ))
        .environmentObject(SessionController())
    }
}
