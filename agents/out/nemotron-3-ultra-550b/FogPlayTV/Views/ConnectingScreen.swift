import SwiftUI

/// Connecting screen — shown during .connecting phase.
/// Shows status text, progress indicator, and Cancel button.
public struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    public init() {}

    public var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            Spacer()

            // Spinner
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(2.0)
                .tint(Theme.Color.brand)

            // Status text
            VStack(spacing: Theme.Spacing.md) {
                Text("Подключение…")
                    .font(Theme.Font.largeTitle)
                    .foregroundStyle(Theme.Color.contentPrimary)

                if !controller.statusText.isEmpty {
                    Text(controller.statusText)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Color.contentSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Spacing.xl)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(.easeOut(duration: Theme.Animation.normal), value: controller.statusText)

            Spacer()

            // Cancel button
            Button("Отмена", systemImage: "xmark.circle.fill", action: controller.stopStream)
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .padding(.bottom, Theme.Spacing.xxxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
    }
}
