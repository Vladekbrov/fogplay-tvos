```swift
// FogPlayTV/Design/Components/ScreenState.swift

import SwiftUI

/// A view that displays the state of a screen (loading, error, or empty) with appropriate messaging and actions.
struct ScreenState: View {
    let state: State
    let retryAction: (() -> Void)?

    enum State {
        case loading
        case error(message: String)
        case empty(message: String)
    }

    var body: some View {
        VStack(spacing: Theme.spacing) {
            switch state {
            case .loading:
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(1.5)
                Text("Загрузка...")
                    .font(Theme.body)
            case .error(let message):
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundColor(Theme.errorText)
                Text(message)
                    .font(Theme.body)
                    .multilineTextAlignment(.center)
                if let retryAction = retryAction {
                    Button("Повторить", action: retryAction)
                        .buttonStyle(.bordered)
                }
            case .empty(let message):
                Image(systemName: "tray")
                    .font(.largeTitle)
                Text(message)
                    .font(Theme.body)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(Theme.safeAreaMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
```

```swift
// FogPlayTV/Design/Components/Controls.swift

import SwiftUI

/// A button that uses the system glass style on tvOS 26 and falls back to a bordered style on earlier versions.
struct GlassButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body)
        }
        .buttonStyle(
            #available(tvOS 26, *) ?
            .glassProminent :
            .bordered
        )
    }
}

/// A chip-style button for filtering or tagging.
struct Chip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.caption)
                .padding(.horizontal, Theme.spacing)
                .padding(.vertical, Theme.spacing / 2)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(isSelected ? Theme.accent : Theme.background)
                )
                .foregroundColor(isSelected ? .white : Theme.secondaryText)
        }
        .buttonStyle(.plain)
    }
}
```

```swift
// FogPlayTV/Design/Components/Cards.swift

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
```

```swift
// FogPlayTV/Design/Components/TabBar.swift

import SwiftUI

/// A tab bar for navigating between the main sections of the app.
struct TabBar: View {
    let selectedTab: Int
    let tabs: [String]
    let onTabChange: (Int) -> Void

    var body: some View {
        HStack(spacing: Theme.spacing) {
            ForEach(0..<tabs.count, id: \.self) { index in
                Button(action: { onTabChange(index) }) {
                    Text(tabs[index])
                        .font(Theme.body)
                        .padding(.horizontal, Theme.spacing)
                        .padding(.vertical, Theme.spacing / 2)
                        .background(
                            Capsule()
                                .fill(selectedTab == index ? Theme.accent : Theme.background)
                        )
                        .foregroundColor(selectedTab == index ? .white : Theme.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(Theme.safeAreaMargin)
        .background(Theme.background.opacity(0.5))
    }
}
```