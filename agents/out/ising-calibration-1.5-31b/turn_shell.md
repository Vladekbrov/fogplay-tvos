```swift
// FogPlayTV/Views/MainMenuView.swift

import SwiftUI

/// The main menu view of the FogPlay app, containing a tab bar for navigation between different sections.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            TabBar(
                selectedTab: selectedTab,
                tabs: ["Игры", "Я играл", "Компьютеры", "Профиль"],
                onTabChange: { index in
                    selectedTab = index
                    // Save the selected tab index to UserDefaults
                    UserDefaults.standard.set(index, forKey: "selectedTab")
                }
            )
            .padding(.top, Theme.safeAreaMargin)

            // Content area for the selected tab
            switch selectedTab {
            case 0:
                CatalogScreen()
            case 1:
                LibraryScreen()
            case 2:
                ComputersScreen()
            case 3:
                ProfileScreen()
            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .onAppear {
            // Load the saved tab index from UserDefaults
            selectedTab = UserDefaults.standard.integer(forKey: "selectedTab")
        }
    }
}
```

```swift
// FogPlayTV/Views/CatalogScreen.swift

import SwiftUI

/// The catalog screen, displaying a grid of games that can be streamed.
struct CatalogScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: Theme.spacing) {
                    ForEach(controller.games, id: \.id) { game in
                        GameCard(game: game) {
                            selectedGame = game
                        }
                    }
                }
                .padding(Theme.safeAreaMargin)
            }
            .navigationTitle("Игры")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            controller.loadGames()
        }
    }
}
```

```swift
// FogPlayTV/Views/LibraryScreen.swift

import SwiftUI

/// The library screen, displaying games that the user has previously played.
struct LibraryScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var selectedGame: FogplayGame?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: Theme.spacing) {
                    ForEach(controller.libraryGames, id: \.id) { game in
                        GameCard(game: game) {
                            selectedGame = game
                        }
                    }
                }
                .padding(Theme.safeAreaMargin)
            }
            .navigationTitle("Я играл")
            .navigationDestination(item: $selectedGame) { game in
                GameScreen(game: game)
            }
        }
        .onAppear {
            controller.loadLibrary()
        }
    }
}
```

```swift
// FogPlayTV/Views/GameCardView.swift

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
```