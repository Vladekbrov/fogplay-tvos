import SwiftUI

// MARK: - Loading View
/// Full-screen loading indicator with optional message.
public struct LoadingView: View {
    private let message: String?

    public init(_ message: String? = nil) {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(1.5)
                .tint(Theme.Color.brand)

            if let message {
                Text(message)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Spacing.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Error View
/// Full-screen error state with retry action.
/// Never relies on colour alone – includes icon, text, and button.
public struct ErrorView: View {
    private let message: String
    private let retryAction: () -> Void
    private let retryLabel: String

    public init(
        _ message: String,
        retryLabel: String = "Повторить",
        retryAction: @escaping () -> Void
    ) {
        self.message = message
        self.retryLabel = retryLabel
        self.retryAction = retryAction
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64, weight: .regular))
                .foregroundStyle(Theme.Color.warning)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.sm) {
                Text("Ошибка")
                    .font(Theme.Font.title2)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Text(message)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Spacing.xl)
            }

            Button(retryLabel, action: retryAction)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Empty View
/// Full-screen empty state with icon, title, subtitle, and optional action.
public struct EmptyView: View {
    private let systemImage: String
    private let title: String
    private let subtitle: String?
    private let actionLabel: String?
    private let action: (() -> Void)?

    public init(
        systemImage: String,
        title: String,
        subtitle: String? = nil,
        actionLabel: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.actionLabel = actionLabel
        self.action = action
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Image(systemName: systemImage)
                .font(.system(size: 72, weight: .regular))
                .foregroundStyle(Theme.Color.contentTertiary)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.sm) {
                Text(title)
                    .font(Theme.Font.title2)
                    .foregroundStyle(Theme.Color.contentPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Color.contentSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Spacing.xl)
                }
            }

            if let actionLabel, let action {
                Button(actionLabel, action: action)
                    .fogPrimaryButtonStyle()
                    .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Color.backgroundPrimary)
    }
}

// MARK: - Inline Variants (for embedding inside other views)
public struct InlineLoadingView: View {
    private let message: String?

    public init(_ message: String? = nil) {
        self.message = message
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Theme.Color.brand)

            if let message {
                Text(message)
                    .font(Theme.Font.callout)
                    .foregroundStyle(Theme.Color.contentSecondary)
            }
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }
}

public struct InlineErrorView: View {
    private let message: String
    private let retryAction: () -> Void

    public init(_ message: String, retryAction: @escaping () -> Void) {
        self.message = message
        self.retryAction = retryAction
    }

    public var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(Theme.Font.title2)
                .foregroundStyle(Theme.Color.warning)
                .accessibilityHidden(true)

            Text(message)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Color.contentPrimary)
                .multilineTextAlignment(.leading)

            Spacer()

            Button("Повторить", action: retryAction)
                .fogSecondaryButtonStyle()
                .controlSize(.regular)
        }
        .padding(Theme.Spacing.lg)
        .fogCardBackground()
    }
}
