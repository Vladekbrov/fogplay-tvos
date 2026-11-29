
import SwiftUI

/// The connecting screen, displayed while waiting for a stream to start.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        VStack(spacing: Theme.spacing) {
            ProgressView()
                .scaleEffect(1.5)
            Text(controller.statusText)
                .font(Theme.body)
                .foregroundColor(.white)
            Button("Отмена") {
                controller.stopStream()
            }
            .buttonStyle(.bordered)
        }
        .padding(Theme.safeAreaMargin)
        .background { AppBackground() }
    }
}
