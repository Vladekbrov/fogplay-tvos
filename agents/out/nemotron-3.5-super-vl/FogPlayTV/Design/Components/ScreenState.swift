import SwiftUI

/// Unified loading / error (with retry) / empty state for content screens.
/// State is always conveyed through icon + text + interactive affordance,
/// never through colour alone.
struct ScreenState: View {
    enum Kind {
        case loading
        case error(message: String)
        case empty(title: String, message: String)
    }
    
    let kind: Kind
    let retryAction: (() -> Void)?
    
    var body: some View {
        VStack(spacing: Theme.spacing) {
            switch kind {
            case .loading:
                ProgressView()
                Text("Загрузка…")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                
            case .error(let message):
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.error)
                
                Text("Ошибка загрузки")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text(message)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                
                if let retryAction {
                    PrimaryButton(action: retryAction) {
                        Label("Попробовать ещё раз", systemImage: "arrow.clockwise")
                    }
                    .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
                }
                
            case .empty(let title, let message):
                Image(systemName: "tray.fill")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.tertiaryText)
                
                Text(title)
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)
                
                Text(message)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
