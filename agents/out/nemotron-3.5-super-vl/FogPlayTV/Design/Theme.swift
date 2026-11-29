import SwiftUI

// MARK: - Theme

/// FogPlay tvOS design system.
///
/// All colours, typography and geometry tokens are defined here.
/// Views must reference these tokens instead of hardcoding values so the
/// app keeps one coherent design language across every screen.
///
/// - Typography uses only `Font.TextStyle` (no hardcoded point sizes).
/// - Colours support the MTS brand red `#ff0032` and never rely on colour
///   alone to convey state.
/// - Geometry encodes the tvOS focus guidelines: minimum 250×150pt focus
///   targets, 60pt safe-area margins, and a 1.05–1.1 focus scale.
enum Theme {
    
    // MARK: - Colours
    
    /// MTS brand accent red: #ff0032.
    static let accent = Color(red: 1.0, green: 0.0, blue: 0.196)
    
    /// Background gradient start colour (black).
    static let backgroundStart = Color.black
    
    /// Background gradient end colour (deep red-black).
    static let backgroundEnd = Color(red: 0.16, green: 0.0, blue: 0.04)
    
    /// Ambient red glow used by `AppBackground`.
    static let glow = Color(red: 1.0, green: 0.0, blue: 0.196).opacity(0.35)
    
    /// Surface colour for cards and list rows (standard material, not glass).
    static let cardSurface = Color.white.opacity(0.08)
    
    /// Primary on-surface text.
    static let primaryText = Color.white
    
    /// Secondary on-surface text.
    static let secondaryText = Color.white.opacity(0.62)
    
    /// Tertiary / caption text.
    static let tertiaryText = Color.white.opacity(0.45)
    
    /// Error / destructive state colour. Never used alone; always paired
    /// with an icon and text label.
    static let error = Color(red: 1.0, green: 0.2, blue: 0.2)
    
    /// Success / positive state colour. Never used alone.
    static let success = Color(red: 0.2, green: 1.0, blue: 0.4)
    
    // MARK: - Typography (system Font.TextStyle only)
    
    /// Screen titles (system largeTitle, ≥ 48pt equivalent on tvOS).
    static let titleFont = Font.largeTitle
    
    /// Section headings (system title).
    static let headingFont = Font.title
    
    /// Body text (system body, ≥ 20pt equivalent on tvOS).
    static let bodyFont = Font.body
    
    /// Captions and metadata (system caption).
    static let captionFont = Font.caption
    
    // MARK: - Geometry
    
    /// Safe-area padding from screen edges (60 pt per tvOS guidelines).
    static let screenPadding: CGFloat = 60
    
    /// Standard inter-element spacing.
    static let spacing: CGFloat = 24
    
    /// Tight spacing for related controls.
    static let smallSpacing: CGFloat = 12
    
    /// Corner radius for cards and containers.
    static let cornerRadius: CGFloat = 16
    
    /// Corner radius for focusable cards.
    static let cardCornerRadius: CGFloat = 20
    
    /// Minimum focus target width (250 pt).
    static let minFocusWidth: CGFloat = 250
    
    /// Minimum focus target height (150 pt).
    static let minFocusHeight: CGFloat = 150
    
    /// Focused scale transform (within the 1.05–1.1 tvOS range).
    static let focusScale: CGFloat = 1.08
    
    /// Shadow radius applied to focused elements.
    static let focusShadowRadius: CGFloat = 24
    
    // MARK: - AppBackground glow geometry
    
    /// Diameter of each ambient glow circle.
    static let glowDiameter: CGFloat = 500
    
    /// Blur radius for ambient glow circles.
    static let glowBlur: CGFloat = 120
}
