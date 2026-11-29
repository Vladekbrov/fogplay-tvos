import SwiftUI

// MARK: - Game card

/// Card representing a catalog game.
/// Minimum focus target 250×150 pt. Focus state via scale + shadow.
struct GameCard: View {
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
                imageView
                
                VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
                    Text(game.name)
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(2)
                    
                    if let price = game.minPrice {
                        Text("\(price, specifier: "%.0f") ₽")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    
                    HStack(spacing: Theme.smallSpacing) {
                        if game.gamepad == "1" {
                            Tag(text: "Геймпад")
                        }
                        if game.savesOnline == "1" {
                            Tag(text: "Облачные сохранения")
                        }
                    }
                }
                .padding(Theme.smallSpacing)
            }
        }
    }
    
    @ViewBuilder
    private var imageView: some View {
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
                .frame(minHeight: Theme.minFocusHeight)
            } else {
                Rectangle().fill(Theme.cardSurface)
                    .frame(minHeight: Theme.minFocusHeight)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }
}

// MARK: - Auto-pick card

/// Card representing one auto-pick candidate (min price / optimum / max power).
struct AutoPickCard: View {
    let category: String
    let candidate: AutoCandidate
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
                Text(category)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.tertiaryText)
                
                Text(candidate.price ?? "—")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text("Тариф \(candidate.tariffId)")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(Theme.spacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        }
    }
}

// MARK: - Server row

/// Row representing a game computer in the servers / active sessions list.
struct ServerRow: View {
    let computer: FogplayComputer
    let gameId: Int
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: Theme.spacing) {
                VStack(alignment: .leading, spacing: Theme.smallSpacing / 2) {
                    Text(computer.name)
                        .font(Theme.headingFont)
                        .foregroundStyle(Theme.primaryText)
                    
                    HStack(spacing: Theme.smallSpacing) {
                        Text(computer.cpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                        Text("·")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.tertiaryText)
                        Text(computer.gpu ?? "—")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                
                Spacer(minLength: 0)
                
                VStack(alignment: .trailing, spacing: Theme.smallSpacing / 2) {
                    pingView
                    
                    if let price = computer.displayPrice {
                        Text("\(price, specifier: "%.0f") ₽/ч")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    
                    Image(systemName: "chevron.right")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .padding(Theme.spacing)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        }
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
    
    @ViewBuilder
    private var pingView: some View {
        if let ping = computer.bestPing, ping != 32767 {
            HStack(spacing: Theme.smallSpacing / 2) {
                Circle()
                    .fill(pingColor(ping))
                    .frame(width: 8, height: 8)
                Text("\(ping) мс")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
            }
        } else {
            Label("Недоступен", systemImage: "exclamationmark.circle")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.error)
        }
    }
    
    private func pingColor(_ ping: Int) -> Color {
        if ping < 50 { return Theme.success }
        if ping < 100 { return Theme.primaryText }
        return Theme.error
    }
}
