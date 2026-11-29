=== FILE: FogPlayTV/Design/Theme.swift ===
import SwiftUI

/// Design system tokens for FogPlay tvOS app.
/// All values follow Apple tvOS Human Interface Guidelines.
enum Theme {
    // MARK: - Colors
    
    /// MTS brand red - primary accent color
    static let mtsRed = Color(red: 1.0, green: 0.0, blue: 0.19)
    
    /// Background gradient start (black)
    static let backgroundStart = Color.black
    
    /// Background gradient end (dark red)
    static let backgroundEnd = Color(red: 0.2, green: 0.0, blue: 0.1)
    
    /// Glow overlay color (MTS red with transparency)
    static let glowColor = Color(red: 1.0, green: 0.0, blue: 0.19).opacity(0.3)
    
    /// Primary text color
    static let textPrimary = Color.white
    
    /// Secondary text color
    static let textSecondary = Color.white.opacity(0.7)
    
    /// Focus highlight color
    static let focusHighlight = Color.mtsRed.opacity(0.3)
    
    // MARK: - Typography (System Font.TextStyle only)
    
    /// Large title for main headings
    static let largeTitle = Font.title
    
    /// Title for section headers
    static let title = Font.title2
    
    /// Headline for card titles
    static let headline = Font.title3
    
    /// Body text for descriptions
    static let body = Font.body
    
    /// Caption for metadata
    static let caption = Font.caption
    
    // MARK: - Spacing & Geometry
    
    /// Minimum focus target width
    static let minFocusWidth: CGFloat = 250
    
    /// Minimum focus target height
    static let minFocusHeight: CGFloat = 150
    
    /// Safe area inset from screen edges
    static let safeArea: CGFloat = 60
    
    /// Standard padding between elements
    static let padding: CGFloat = 20
    
    /// Card corner radius
    static let cardCornerRadius: CGFloat = 12
    
    /// Focus scale factor
    static let focusScale: CGFloat = 1.1
    
    /// Focus shadow offset
    static let focusShadowRadius: CGFloat = 16
    
    // MARK: - Animation
    
    /// Standard animation duration
    static let animationDuration: Double = 0.2
    
    /// Focus animation curve
    static let focusCurve = Animation.easeInOut(duration: 0.15)
}
=== END ===

=== FILE: FogPlayTV/Design/AppBackground.swift ===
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
=== END ===