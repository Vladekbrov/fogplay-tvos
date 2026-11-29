=== FILE: FogPlayTV/Design/Theme.swift ===
import SwiftUI

/// Centralised design-token system for the FogPlay tvOS app.
/// All colours, typography, spacing and geometry constants live here.
/// No magic numbers should appear anywhere else in the UI layer.
public enum Theme {

    // MARK: - Colour

    /// MTS brand red #FF0032
    public static let accent = Color(red: 1.0, green: 0.0, blue: 0.196)

    /// Semantic colours built on top of the brand colour and system materials.
    public enum Color {
        /// Primary brand accent – used for focus rings, primary buttons, highlights.
        public static let brand = Theme.accent

        /// Background hierarchy
        public static let backgroundPrimary   = Color.black
        public static let backgroundSecondary = Color(.systemGray6).opacity(0.15)
        public static let backgroundTertiary  = Color(.systemGray5).opacity(0.1)

        /// Content hierarchy
        public static let contentPrimary   = Color.white
        public static let contentSecondary = Color.white.opacity(0.72)
        public static let contentTertiary  = Color.white.opacity(0.48)
        public static let contentDisabled  = Color.white.opacity(0.28)

        /// State colours (always paired with icon + text, never colour alone)
        public static let success = Color.green
        public static let warning = Color.orange
        public static let error   = Color.red
        public static let info    = Color.blue

        /// Glass / material layers (content layer, NOT functional controls)
        public static let glassRegular     = Material.regular
        public static let glassThin        = Material.thin
        public static let glassUltraThin   = Material.ultraThin
        public static let glassThick       = Material.thick
    }

    // MARK: - Typography
    /// Only system `Font.TextStyle` values – no hard-coded point sizes.
    /// Minimum body size on tvOS is 29 pt; titles start at 48 pt.
    public enum Font {
        public static let largeTitle   = SwiftUI.Font.largeTitle      // ≥ 48 pt
        public static let title1       = SwiftUI.Font.title           // ≥ 38 pt
        public static let title2       = SwiftUI.Font.title2          // ≥ 32 pt
        public static let title3       = SwiftUI.Font.title3          // ≥ 28 pt
        public static let headline     = SwiftUI.Font.headline        // ≥ 25 pt, semibold
        public static let body         = SwiftUI.Font.body            // ≥ 29 pt
        public static let callout      = SwiftUI.Font.callout         // ≥ 24 pt
        public static let subheadline  = SwiftUI.Font.subheadline     // ≥ 22 pt
        public static let footnote     = SwiftUI.Font.footnote        // ≥ 19 pt (use sparingly)
        public static let caption1     = SwiftUI.Font.caption         // ≥ 17 pt
        public static let caption2     = SwiftUI.Font.caption2        // ≥ 15 pt (avoid)
    }

    /// Font weights used across the app.
    public enum Weight {
        public static let regular = Font.Weight.regular
        public static let medium  = Font.Weight.medium
        public static let semibold = Font.Weight.semibold
        public static let bold    = Font.Weight.bold
    }

    // MARK: - Spacing / Geometry
    /// Base unit = 8 pt. All spacing is a multiple of this unit.
    public static let base: CGFloat = 8

    public enum Spacing {
        public static let xs  = Theme.base * 1   // 8
        public static let sm  = Theme.base * 2   // 16
        public static let md  = Theme.base * 3   // 24
        public static let lg  = Theme.base * 4   // 32
        public static let xl  = Theme.base * 6   // 48
        public static let xxl = Theme.base * 8   // 64
        public static let xxxl = Theme.base * 12 // 96
    }

    /// Safe-area inset from screen edges (tvOS guideline: 60 pt).
    public static let safeInset: CGFloat = 60

    /// Minimum focusable target size (Apple guideline: 250 × 150 pt).
    public static let minFocusWidth:  CGFloat = 250
    public static let minFocusHeight: CGFloat = 150

    /// Corner radii
    public enum Radius {
        public static let sm  = Theme.base * 1   // 8
        public static let md  = Theme.base * 2   // 16
        public static let lg  = Theme.base * 3   // 24
        public static let xl  = Theme.base * 4   // 32
        public static let pill = 999
    }

    /// Shadow tokens for focused elevation.
    public enum Shadow {
        public static let focusRadius: CGFloat = 24
        public static let focusOpacity: Double = 0.35
        public static let focusY: CGFloat = 8
        public static let cardRadius: CGFloat = 16
        public static let cardOpacity: Double = 0.25
        public static let cardY: CGFloat = 4
    }

    /// Animation durations (respect Reduce Motion).
    public enum Animation {
        public static let fast  = 0.15
        public static let normal = 0.25
        public static let slow  = 0.35
    }

    // MARK: - Focus Scale
    /// Standard focus scale for cards and buttons (1.05 – 1.10).
    public static let focusScale: CGFloat = 1.07

    // MARK: - Grid / Layout
    /// Preferred number of cards per row on 1920 px wide screen.
    public static let preferredCardsPerRow = 6

    /// Card aspect ratios
    public enum AspectRatio {
        /// Standard game card (poster style)
        public static let poster: CGFloat = 2.0 / 3.0   // 2:3
        /// Wide banner (16:9)
        public static let banner: CGFloat = 16.0 / 9.0
        /// Square
        public static let square: CGFloat = 1.0
    }
}

// MARK: - Convenience extensions
public extension View {
    /// Applies the standard focus effect used across the app.
    func fogFocusEffect(isFocused: Bool) -> some View {
        self
            .scaleEffect(isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: Theme.Color.brand.opacity(isFocused ? Theme.Shadow.focusOpacity : 0),
                radius: isFocused ? Theme.Shadow.focusRadius : 0,
                y: isFocused ? Theme.Shadow.focusY : 0
            )
            .animation(.easeOut(duration: Theme.Animation.fast), value: isFocused)
    }

    /// Standard card background material.
    func fogCardBackground() -> some View {
        self.background(Theme.Color.glassRegular, in: RoundedRectangle(cornerRadius: Theme.Radius.lg))
    }

    /// Standard primary button style (glass prominent on tvOS 26, fallback otherwise).
    @ViewBuilder
    func fogPrimaryButtonStyle() -> some View {
        if #available(tvOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// Standard secondary button style.
    @ViewBuilder
    func fogSecondaryButtonStyle() -> some View {
        if #available(tvOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Design/AppBackground.swift ===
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
=== END ===