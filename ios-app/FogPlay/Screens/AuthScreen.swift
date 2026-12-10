import SwiftUI
import FogPlayCore

/// Экран авторизации — сценарий обычной версии клиента (телефон → код из
/// SMS) в оформлении концепта GigaStudio: тёмный фон, стеклянные поля,
/// акцент iOS-blue.
struct AuthScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var phone = "79"
    @State private var code = ""
    @State private var step: Step = .start
    @FocusState private var focused: Field?

    private enum Field { case phone, code }

    private enum Step: Equatable {
        case start, phone, otp
    }

    private var effectiveStep: Step {
        if case .otp = store.phase { return .otp }
        return step
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header

                switch effectiveStep {
                case .start: startPane
                case .phone: phonePane
                case .otp: otpPane
                }

                if let error = store.errorText, !error.isEmpty {
                    Text(error)
                        .font(Theme.body)
                        .foregroundStyle(Theme.iosRed)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.gutter)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 80)
            .padding(.bottom, 48)
        }
        .onAppear { focused = effectiveStep == .otp ? .code : .phone }
    }

    // MARK: - Шапка

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.tint)

            Text("FogPlay")
                .font(Theme.screenTitle)
                .foregroundStyle(.white)

            Text("Платформа туманного гейминга")
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
        }
    }

    // MARK: - Старт

    private var startPane: some View {
        VStack(spacing: 16) {
            Text("Войдите по номеру МТС, чтобы играть в облаке")
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
                .multilineTextAlignment(.center)

            TintButton(title: "Войти", symbol: "arrow.right", isProminent: true) {
                step = .phone
            }
        }
    }

    // MARK: - Телефон

    private var phonePane: some View {
        VStack(spacing: 16) {
            Text("Введите номер телефона любого оператора")
                .font(Theme.bodyLarge)
                .foregroundStyle(.white)

            glassField {
                HStack(spacing: 12) {
                    Image(systemName: "phone")
                        .foregroundStyle(Theme.labelSecondary)
                    TextField("+7", text: $phone)
                        .focused($focused, equals: .phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                        .foregroundStyle(.white)
                        .font(Theme.bodyLarge)
                }
            }

            TintButton(title: "Далее", symbol: "arrow.right", isProminent: true) {
                store.submitPhone(phone)
            }

            Text("Нажимая «Далее», вы принимаете Пользовательское соглашение и даёте согласие на обработку персональных данных")
                .font(Theme.caption)
                .foregroundStyle(Theme.labelTertiary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Код из SMS

    private var otpPane: some View {
        VStack(spacing: 16) {
            Text("Введите код из SMS")
                .font(Theme.bodyLarge)
                .foregroundStyle(.white)

            if case .otp(let sentTo) = store.phase {
                Text("Отправлено на \(sentTo)")
                    .font(Theme.body)
                    .foregroundStyle(Theme.labelSecondary)
            }

            glassField {
                HStack(spacing: 12) {
                    Image(systemName: "lock")
                        .foregroundStyle(Theme.labelSecondary)
                    SecureField("Код из SMS", text: $code)
                        .focused($focused, equals: .code)
                        .keyboardType(.numberPad)
                        .foregroundStyle(.white)
                        .font(Theme.bodyLarge)
                }
            }

            TintButton(title: "Подтвердить", isProminent: true) {
                store.submitOTP(code)
            }

            HStack(spacing: 16) {
                Button("Отправить код повторно") {
                    store.submitPhone(phone)
                }
                .font(Theme.body)
                .foregroundStyle(Theme.tint)

                Button("Войти с другим номером") {
                    store.backToPhone()
                    step = .phone
                }
                .font(Theme.body)
                .foregroundStyle(Theme.tint)
            }
        }
    }

    // MARK: - Поле ввода

    /// Поле ввода: на iOS 26 стекло не нужно — это контентный слой,
    /// поэтому стандартный материал + обводка.
    @ViewBuilder
    private func glassField<Content: View>(_ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
    }
}