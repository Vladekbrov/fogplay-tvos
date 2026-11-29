import SwiftUI

/// Login screen: phone entry, then SMS code entry.
/// The stage is driven by controller.phase (.login vs .otp).
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var isInputFocused: Bool
    @State private var phoneInput = ""
    @State private var otpInput = ""

    var body: some View {
        Group {
            if controller.phase == .otp {
                otpStage
            } else {
                phoneStage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
        .onAppear { isInputFocused = true }
    }

    // MARK: - Phone stage

    private var phoneStage: some View {
        VStack(spacing: Theme.spacing) {
            Text("Вход в FogPlay")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.primaryText)

            TextField("Номер телефона", text: $phoneInput)
                .font(Theme.bodyFont)
                .focused($isInputFocused)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .padding(Theme.smallSpacing)
                .background(Theme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            if let error = controller.errorText, !error.isEmpty {
                authErrorView(message: error, retry: {
                    controller.submitPhone(phoneInput)
                })
            }

            PrimaryButton(action: {
                controller.submitPhone(phoneInput)
            }) {
                Text("Получить код")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            Spacer(minLength: 0)
        }
        .padding(Theme.screenPadding)
    }

    // MARK: - OTP stage

    private var otpStage: some View {
        VStack(spacing: Theme.spacing) {
            Text("Код подтверждения")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.primaryText)

            Text(controller.phoneNumber)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)

            SecureField("Код из SMS", text: $otpInput)
                .font(Theme.bodyFont)
                .focused($isInputFocused)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .padding(Theme.smallSpacing)
                .background(Theme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            if let error = controller.errorText, !error.isEmpty {
                authErrorView(message: error, retry: {
                    controller.submitOTP(otpInput)
                })
            }

            HStack(spacing: Theme.smallSpacing) {
                SecondaryButton(action: {
                    controller.backToPhone()
                }) {
                    Label("Назад", systemImage: "chevron.left")
                }
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

                PrimaryButton(action: {
                    controller.submitOTP(otpInput)
                }) {
                    Text("Войти")
                }
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
            }

            Spacer(minLength: 0)
        }
        .padding(Theme.screenPadding)
    }

    // MARK: - Error with retry

    @ViewBuilder
    private func authErrorView(message: String, retry: @escaping () -> Void) -> some View {
        VStack(spacing: Theme.smallSpacing) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.error)

            Text(message)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)

            PrimaryButton(action: retry) {
                Label("Попробовать ещё раз", systemImage: "arrow.clockwise")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
    }
}
