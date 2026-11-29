import SwiftUI

/// App-wide background: black-to-red gradient with MTS red glow.
///
/// Built on a `Rectangle` shape filled with a `LinearGradient`, with glow
/// circles added as overlays. A `ZStack` of full-screen circles is avoided
/// because it inflates the layout and can push content off screen.
struct AppBackground: View {
    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Theme.backgroundStart, Theme.backgroundEnd],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(alignment: .topLeading) {
                glowCircle
                    .offset(x: -Theme.glowDiameter * 0.25,
                            y: -Theme.glowDiameter * 0.25)
            }
            .overlay(alignment: .bottomTrailing) {
                glowCircle
                    .offset(x: Theme.glowDiameter * 0.25,
                            y: Theme.glowDiameter * 0.25)
            }
            .ignoresSafeArea()
    }
    
    private var glowCircle: some View {
        Circle()
            .fill(Theme.glow)
            .blur(radius: Theme.glowBlur)
            .frame(width: Theme.glowDiameter, height: Theme.glowDiameter)
    }
}
