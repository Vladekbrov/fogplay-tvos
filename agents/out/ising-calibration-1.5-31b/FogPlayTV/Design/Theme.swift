
import SwiftUI

/// Design system for FogPlay TV app.
/// Centralizes color, typography, and layout constants to ensure consistency across the UI.
enum Theme {
    // MARK: - Colors

    /// Primary brand color: MTS red. Used for accents, buttons, and active states.
    static let accent = Color(red: 1.0, green: 0.0, blue: 0.2)

    /// Background color for the app's dark theme.
    static let background = Color.black

    /// Color for text that is not the main focus, such as secondary labels or hints.
    static let secondaryText = Color.gray.opacity(0.7)

    /// Color for text that indicates an error or negative state.
    static let errorText = Color.red

    // MARK: - Typography

    /// Font style for large titles, such as the main app title or section headers.
    static let largeTitle = Font.system(size: 48, weight: .bold)

    /// Font style for standard body text.
    static let body = Font.system(size: 29)

    /// Font style for smaller text, such as captions or footnotes.
    static let caption = Font.system(size: 20)

    // MARK: - Spacing and Geometry

    /// Standard spacing unit used for margins and padding.
    static let spacing: CGFloat = 20

    /// Minimum width for a focusable interactive element.
    static let minFocusWidth: CGFloat = 250

    /// Minimum height for a focusable interactive element.
    static let minFocusHeight: CGFloat = 150

    /// Safe area margin from the edges of the screen.
    static let safeAreaMargin: CGFloat = 60
}
