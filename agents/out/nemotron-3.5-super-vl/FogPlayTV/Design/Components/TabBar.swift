import SwiftUI

/// Top pill tab bar for the four main shell sections.
/// Every item has an icon and a text label; active state uses background + colour.
enum Tab: Int, CaseIterable, Identifiable {
    case games, library, computers, profile
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Я играл"
        case .computers: return "Компьютеры"
        case .profile: return "Профиль"
        }
    }
    
    var icon: String {
        switch self {
        case .games: return "gamecontroller"
        case .library: return "clock.fill"
        case .computers: return "desktopcomputer"
        case .profile: return "person.fill"
        }
    }
}

struct TabBar: View {
    @Binding var selected: Tab
    
    var body: some View {
        HStack(spacing: Theme.smallSpacing) {
            ForEach(Tab.allCases) { tab in
                Button(action: { selected = tab }) {
                    VStack(spacing: Theme.smallSpacing / 2) {
                        Image(systemName: tab.icon)
                            .font(Theme.bodyFont)
                        Text(tab.title)
                            .font(Theme.captionFont)
                    }
                    .foregroundStyle(selected == tab ? Theme.primaryText : Theme.tertiaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.smallSpacing)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.cornerRadius)
                            .fill(selected == tab ? Theme.accent : Color.clear)
                    )
                }
                .focusableStyle()
            }
        }
        .padding(Theme.screenPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .fill(Theme.cardSurface)
        )
        .padding(.horizontal, Theme.screenPadding)
    }
}
