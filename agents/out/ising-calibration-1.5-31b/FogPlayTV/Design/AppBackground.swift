
import SwiftUI

/// A background view for the FogPlay TV app, featuring a black-to-red gradient with a red glow overlay.
struct AppBackground: View {
    var body: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Theme.background,
                Theme.accent.opacity(0.3)
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(
            Circle()
                .fill(Theme.accent.opacity(0.2))
                .frame(width: 300, height: 300)
                .offset(x: -200, y: -200)
                .blur(radius: 50)
        )
        .overlay(
            Circle()
                .fill(Theme.accent.opacity(0.2))
                .frame(width: 400, height: 400)
                .offset(x: 200, y: 200)
                .blur(radius: 50)
        )
        .edgesIgnoringSafeArea(.all)
    }
}
