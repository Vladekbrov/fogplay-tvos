import SwiftUI

/// Shared screen state components for loading, error, and empty states.
struct ScreenState<Content: View>: View {
    let state: LoadState
    let retryAction: () -> Void
    let content: Content
    
    init(
        state: LoadState,
        retryAction: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.state = state
        self.retryAction = retryAction
        self.content = content()
    }
    
    var body: some View {
        switch state {
        case .loading:
            ProgressView("Загрузка...")
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
        case .error(let message):
            VStack(spacing: Theme.padding) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.mtsRed)
                
                Text(message)
                    .font(.title3)
                    .foregroundColor(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                RetryButton(action: retryAction)
            }
            .padding()
            
        case .empty(let message):
            VStack(spacing: Theme.padding) {
                Image(systemName: "container.badge.questionmark")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.textSecondary)
                
                Text(message)
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding()
            
        case .success:
            content
        }
    }
}

enum LoadState {
    case loading
    case error(String)
    case empty(String)
    case success
}

/// Standard retry button with focus state
struct RetryButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text("Повторить")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(.vertical, 12)
                .padding(.horizontal, 32)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Theme.mtsRed)
                )
        }
        .buttonStyle(RetryButtonStyle())
    }
}

struct RetryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Loading View
struct LoadingView: View {
    let message: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                .scaleEffect(2.0)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
        }
        .padding()
    }
}

// MARK: - Error View
struct ErrorView: View {
    let message: String
    let retryAction: () -> Void
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(Theme.mtsRed)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            RetryButton(action: retryAction)
        }
        .padding()
    }
}

// MARK: - Empty State View
struct EmptyStateView: View {
    let message: String
    let systemImage: String
    
    var body: some View {
        VStack(spacing: Theme.padding) {
            Image(systemName: systemImage)
                .font(.system(size: 60))
                .foregroundColor(Theme.textSecondary)
            
            Text(message)
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding()
    }
}
