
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
