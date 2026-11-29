import SwiftUI

/// Full-screen app background.
/// Built as a single `Rectangle` filled with a black-to-brand-red gradient
/// plus a subtle radial glow centred on the middle-top area.
/// No `ZStack` of large circles – the rectangle sizes itself to the screen
/// and never inflates the layout.
public struct AppBackground: View {

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Rectangle()
                .fill(backgroundGradient(in: size))
                .overlay(alignment: .top) {
                    if !reduceTransparency {
                        radialGlow(in: size)
                            .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }

    // MARK: - Gradient
    private func backgroundGradient(in size: CGSize) -> LinearGradient {
        // Black → deep brand red (≈ 15 % down) → black again.
        // Keeps the screen predominantly dark while giving a subtle red horizon.
        LinearGradient(
            colors: [
                Theme.Color.backgroundPrimary,
                Theme.Color.brand.opacity(0.18),
                Theme.Color.backgroundPrimary
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Radial glow
    private func radialGlow(in size: CGSize) -> some View {
        let radius = min(size.width, size.height) * 0.55
        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Theme.Color.brand.opacity(0.22),
                        Theme.Color.brand.opacity(0.08),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: radius
                )
            )
            .frame(width: radius * 2, height: radius * 2)
            .offset(y: -radius * 0.35) // centre slightly above middle
            .blur(radius: reduceMotion ? 0 : radius * 0.25)
            .opacity(reduceMotion ? 0.6 : 1.0)
            .animation(.easeInOut(duration: Theme.Animation.slow), value: reduceMotion)
    }
}

// MARK: - Preview
#Preview("AppBackground") {
    AppBackground()
        .environmentObject(Theme.self)
        .frame(width: 1920, height: 1080)
}
