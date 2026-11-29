```swift
// FogPlayTV/Design/Theme.swift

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
```

```swift
// FogPlayTV/Design/AppBackground.swift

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
```