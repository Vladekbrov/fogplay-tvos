
import SwiftUI

/// A view that displays the state of a screen (loading, error, or empty) with appropriate messaging and actions.
struct ScreenState: View {
    let state: State
    let retryAction: (() -> Void)?

    enum State {
        case loading
        case error(message: String)
        case empty(message: String)
    }

    var body: some View {
        VStack(spacing: Theme.spacing) {
            switch state {
            case .loading:
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(1.5)
                Text("Загрузка...")
                    .font(Theme.body)
            case .error(let message):
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundColor(Theme.errorText)
                Text(message)
                    .font(Theme.body)
                    .multilineTextAlignment(.center)
                if let retryAction = retryAction {
                    Button("Повторить", action: retryAction)
                        .buttonStyle(.bordered)
                }
            case .empty(let message):
                Image(systemName: "tray")
                    .font(.largeTitle)
                Text(message)
                    .font(Theme.body)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(Theme.safeAreaMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
