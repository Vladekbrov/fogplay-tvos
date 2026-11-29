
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
