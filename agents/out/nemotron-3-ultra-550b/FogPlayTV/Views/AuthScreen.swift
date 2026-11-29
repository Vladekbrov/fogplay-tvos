import SwiftUI

/// Authentication screen — phone entry then SMS code.
/// Phase .login = phone, .otp = code. Uses controller.submitPhone / submitOTP / backToPhone.
public struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var focusedField: Field?

    private enum Field { case phone, code }

    public init() {}

    public var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            Spacer()

            // Logo / Brand
            VStack(spacing: Theme.Spacing.md) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 80, weight: .regular))
                    .foregroundStyle(Theme.Color.brand)

                Text("MTS FogPlay")
                    .font(Theme.Font.largeTitle)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Text(controller.phase == .login ? "Вход по номеру телефона" : "Введите код из SMS")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
            }

            // Input field
            VStack(spacing: Theme.Spacing.lg) {
                if controller.phase == .login {
                    phoneField
                } else {
                    codeField
                }

                if let error = controller.errorText {
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(Theme.Color.warning)
                        Text(error)
                            .font(Theme.Font.callout)
                            .foregroundStyle(Theme.Color.warning)
                        Spacer()
                    }
                    .padding(Theme.Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .fill(Theme.Color.warning.opacity(0.1))
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(maxWidth: 600)
            .animation(.easeOut(duration: Theme.Animation.normal), value: controller.phase)

            Spacer()

            // Back button (only in OTP phase)
            if case .otp = controller.phase {
                Button("Назад", systemImage: "chevron.left", action: controller.backToPhone)
                    .fogSecondaryButtonStyle()
                    .controlSize(.large)
            }

            // Version
            Text("v\(controller.appVersion) (\(controller.appBuild))")
                .font(Theme.Font.caption1)
                .foregroundStyle(Theme.Color.contentTertiary)
                .padding(.bottom, Theme.Spacing.xl)
        }
        .padding(.horizontal, Theme.safeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .onAppear {
            focusedField = controller.phase == .login ? .phone : .code
        }
        .onChange(of: controller.phase) { _, newPhase in
            focusedField = newPhase == .login ? .phone : .code
        }
    }

    // MARK: - Phone Field
    private var phoneField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Номер телефона")
                .font(Theme.Font.headline)
                .foregroundStyle(Theme.Color.contentPrimary)

            TextField("7 9XX XXX XX XX", text: Binding(
                get: { controller.phoneNumber },
                set: { controller.phoneNumber = $0.filter(\.isNumber) }
            ))
            .font(Theme.Font.title2)
            .foregroundStyle(Theme.Color.contentPrimary)
            .keyboardType(.phonePad)
            .textContentType(.telephoneNumber)
            .focused($focusedField, equals: .phone)
            .onSubmit { submitPhone() }
            .padding(Theme.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .fill(Theme.Color.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .stroke(
                                focusedField == .phone ? Theme.Color.brand : Theme.Color.contentTertiary,
                                lineWidth: focusedField == .phone ? 3 : 1
                            )
                    )
            )
            .fogFocusEffect(isFocused: focusedField == .phone)

            Button("Продолжить", systemImage: "arrow.right", action: submitPhone)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(controller.isBusy || controller.phoneNumber.count < 10)
        }
    }

    // MARK: - Code Field
    private var codeField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Код из SMS")
                .font(Theme.Font.headline)
                .foregroundStyle(Theme.Color.contentPrimary)

            SecureField("••••", text: Binding(
                get: { controller.phoneNumber }, // reuse field for code input
                set: { controller.phoneNumber = $0.filter(\.isNumber) }
            ))
            .font(Theme.Font.title2)
            .foregroundStyle(Theme.Color.contentPrimary)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($focusedField, equals: .code)
            .onSubmit { submitCode() }
            .padding(Theme.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .fill(Theme.Color.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .stroke(
                                focusedField == .code ? Theme.Color.brand : Theme.Color.contentTertiary,
                                lineWidth: focusedField == .code ? 3 : 1
                            )
                    )
            )
            .fogFocusEffect(isFocused: focusedField == .code)

            Button("Войти", systemImage: "checkmark", action: submitCode)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(controller.isBusy || controller.phoneNumber.count != 4)
        }
    }

    private func submitPhone() {
        let phone = controller.phoneNumber.filter(\.isNumber)
        guard phone.count >= 10 else { return }
        controller.submitPhone(phone)
    }

    private func submitCode() {
        let code = controller.phoneNumber.filter(\.isNumber)
        guard code.count == 4 else { return }
        controller.submitOTP(code)
    }
}
