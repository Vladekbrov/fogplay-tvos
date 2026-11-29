import SwiftUI

/// Connecting screen shown while the app enters the .connecting phase.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        VStack(spacing: Theme.spacing) {
            ProgressView()

            Text(controller.statusText)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)

            PrimaryButton(action: {
                controller.stopStream()
            }) {
                Text("Отмена")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
    }
}
