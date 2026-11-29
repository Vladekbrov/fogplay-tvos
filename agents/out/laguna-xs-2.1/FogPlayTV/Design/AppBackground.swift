import SwiftUI

/// Custom shape for the black-to-red gradient background.
/// Built as a Shape with overlays to avoid ZStack layout inflation.
struct AppBackground: View {
    var body: some View {
        // Gradient base shape
        LinearGradient(
            gradient: Gradient(colors: [
                Theme.backgroundStart,
                Theme.backgroundEnd
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
        // Glow overlay effect - positioned to not affect layout
        .overlay(
            GlowOverlay()
        )
        // Ensure it fills the entire screen
        .ignoresSafeArea()
    }
}

/// Dedicated glow overlay shape that renders the MTS red glow effect.
/// Uses radial gradient for natural glow appearance.
struct GlowOverlay: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        // Create a large oval centered in the screen
        let center = CGPoint(x: rect.midX, y: rect.height * 0.4)
        let maxDimension = max(rect.width, rect.height) * 1.5
        
        path.addEllipse(
            center: center,
            radius: CGSize(width: maxDimension / 2, height: maxDimension / 2)
        )
        
        return path
    }
    
    // Custom fill with radial gradient for glow effect
    func fill(content: Color, in context: GraphicsContext, rect: CGRect) {
        let center = CGPoint(x: rect.midX, y: rect.height * 0.4)
        let maxDimension = max(rect.width, rect.height) * 1.5
        
        let gradient = Gradient.radial(
            colors: [
                Theme.glowColor,
                Theme.glowColor.opacity(0.1),
                Theme.glowColor.opacity(0)
            ],
            center: center,
            radius: maxDimension / 2
        )
        
        context.fill(
            path(in: rect),
            with: .radialGradient(
                gradient,
                center: center,
                radius: maxDimension / 2
            )
        )
    }
}

// MARK: - Preview
struct AppBackground_Previews: PreviewProvider {
    static var previews: some View {
        AppBackground()
            .previewDevice("Apple TV 4K")
    }
}
