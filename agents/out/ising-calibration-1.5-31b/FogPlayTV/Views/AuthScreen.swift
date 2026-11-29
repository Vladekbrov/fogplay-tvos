
import SwiftUI

/// The authentication screen, handling phone number entry and OTP verification.
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var phoneNumber = ""
    @State private var otpCode = ""
    @FocusState private var isPhoneNumberFocused: Bool
    @FocusState private var isOtpCodeFocused: Bool

    var body: some View {
        VStack(spacing: Theme.spacing) {
            Text("Вход")
                .font(Theme.largeTitle)
                .foregroundColor(.white)
                .padding(.bottom, Theme.spacing)

            if controller.phase == .login {
                TextField("Номер телефона", text: $phoneNumber)
                    .keyboardType(.phonePad)
                    .focused($isPhoneNumberFocused)
                    .onSubmit {
                        controller.submitPhone(phoneNumber)
                    }
            } else if controller.phase == .otp {
                TextField("Код из SMS", text: $otpCode)
                    .keyboardType(.numberPad)
                    .focused($isOtpCodeFocused)
                    .onSubmit {
                        controller.submitOTP(otpCode)
                    }
                Button("Назад к номеру телефона") {
                    controller.backToPhone()
                }
                .buttonStyle(.bordered)
            }

            if let error = controller.errorText {
                Text(error)
                    .font(Theme.caption)
                    .foregroundColor(Theme.errorText)
            }

            Button(controller.phase == .login ? "Получить код" : "Войти") {
                if controller.phase == .login {
                    controller.submitPhone(phoneNumber)
                } else {
                    controller.submitOTP(otpCode)
                }
            }
            .buttonStyle(.prominent)
            .disabled(controller.isBusy)
        }
        .padding(Theme.safeAreaMargin)
        .background { AppBackground() }
        .onAppear {
            if controller.phase == .login {
                isPhoneNumberFocused = true
            } else {
                isOtpCodeFocused = true
            }
        }
    }
}
