import SwiftUI
import FogPlayCore

/// Экран авторизации: телефон → код из SMS.
///
/// Сценарий взят с сайта: «авторизуйся по номеру телефона, привяжи карту и
/// оплати первый час». На tvOS ввод идёт с пульта, поэтому стартовый фокус
/// всегда на поле ввода (FOCUS-06).
struct AuthScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var phone = "79"
    @State private var code = ""
    @FocusState private var focused: Field?

    private enum Field { case phone, code }

    private var isOTP: Bool {
        if case .otp = store.phase { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 32) {
            VStack(spacing: 12) {
                Text("FogPlay")
                    .font(Theme.screenTitle)
                    .bold()
                    .focusable(true)
                Text(isOTP ? "Введите код из SMS" : "Войдите по номеру МТС")
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .focusable(true)
            }

            if isOTP {
                SecureField("Код из SMS", text: $code)
                    .focused($focused, equals: .code)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { store.submitOTP(code) }

                HStack(spacing: 24) {
                    Button("Подтвердить") { store.submitOTP(code) }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .disabled(store.isBusy)
                    Button("Другой номер") { store.backToPhone() }
                        .buttonStyle(.bordered)
                        .disabled(store.isBusy)
                }
            } else {
                TextField("Номер телефона", text: $phone)
                    .focused($focused, equals: .phone)
                    .textContentType(.telephoneNumber)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { store.submitPhone(phone) }

                Button("Получить код") { store.submitPhone(phone) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(store.isBusy)

                Text("Плати только за faktichски отыгранные минуты — от 35 ₽/час")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .focusable(true)
            }

            if let error = store.errorText, !error.isEmpty {
                ScreenState(kind: .error(error)) {
                    isOTP ? store.submitOTP(code) : store.submitPhone(phone)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.safeInset)
        .onAppear { focused = isOTP ? .code : .phone }
        .onChange(of: store.phase) { _ in focused = isOTP ? .code : .phone }
    }
}