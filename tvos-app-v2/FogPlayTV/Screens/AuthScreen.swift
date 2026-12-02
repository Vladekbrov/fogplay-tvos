import SwiftUI
import FogPlayCore

/// Экран авторизации — по образцу `PhoneFogplayAuthFragment`
/// (`fragment_mts_auth.xml`) из обычной версии клиента.
///
/// Три состояния, как в APK:
/// 1. `startContainer` — логотип МТС, «FOG PLAY» капсом, «Платформа
///    туманного гейминга», большая кнопка «Войти»;
/// 2. `phoneInputContainer` — «Введите номер телефона любого оператора»,
///    поле с подсказкой «+7», кнопка «Далее», текст соглашения;
/// 3. `otpInputContainer` — «Введите код из SMS», номер, код из 4 цифр,
///    «Отправить код повторно», «Войти с другим номером».
///
/// Плюс четвёртое — загрузка (`loadingNotice`): круги, прелоадер, спиннер.
struct AuthScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var phone = "79"
    @State private var code = ""
    @State private var step: Step = .start
    @FocusState private var focused: Field?

    private enum Field { case phone, code }

    /// Какой из контейнеров показывать (в APK это visibility-переключение).
    private enum Step: Equatable {
        case start, phone, otp
    }

    /// Пока приложение ждёт ответа сервера, показываем прелоадер — как
    /// `loadingNotice` в APK.
    private var effectiveStep: Step {
        if case .otp = store.phase { return .otp }
        return step
    }

    var body: some View {
        ZStack {
            if store.isBusy {
                loading
            } else {
                switch effectiveStep {
                case .start: startScreen
                case .phone: phoneScreen
                case .otp: otpScreen
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.safeInset)
        .onAppear { focused = effectiveStep == .otp ? .code : .phone }
        .onChange(of: store.phase) { _ in focused = effectiveStep == .otp ? .code : .phone }
    }

    // MARK: - 1. Старт (startContainer)

    private var startScreen: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "circle.hexagongrid.fill")
                .font(.system(size: 92))
                .foregroundStyle(Theme.accent)
                .focusable(true)

            Text("FOG PLAY")
                .font(.system(size: 52, weight: .bold, design: .default))
                .tracking(2)
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            Text("Платформа туманного гейминга")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            ConnectButton(title: "Войти") {
                // В APK кнопка стартового экрана только открывает поле
                // ввода номера — запрос уходит с «Далее».
                step = .phone
            }
            .padding(.top, 32)
            Spacer()
        }
    }

    // MARK: - 2. Телефон (phoneInputContainer)

    private var phoneScreen: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Введите номер телефона любого оператора")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            TextField("+7", text: $phone)
                .focused($focused, equals: .phone)
                .textContentType(.telephoneNumber)
                .font(Theme.sectionTitle)
                .frame(width: 640, height: 68)
                .submitLabel(.continue)
                .onSubmit { store.submitPhone(phone) }

            ConnectButton(title: "Далее") {
                store.submitPhone(phone)
            }
            .disabled(phone.count < 11)

            if let error = store.errorText, !error.isEmpty {
                ScreenState(kind: .error(error)) {
                    store.submitPhone(phone)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer()

            Text("Нажимая «Далее», Вы принимаете Пользовательское соглашение и даёте согласие на обработку персональных данных")
                .font(Theme.badge)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: 720, alignment: .leading)
                .focusable(true)
        }
    }

    // MARK: - 3. Код из SMS (otpInputContainer)

    private var otpScreen: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Введите код из SMS")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            if case .otp(let sentTo) = store.phase {
                Text("Отправлено на \(sentTo)")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .focusable(true)
            }

            SecureField("Код из SMS", text: $code)
                .focused($focused, equals: .code)
                .font(Theme.screenTitle)
                .tracking(8)
                .frame(width: 420, height: 72)
                .submitLabel(.continue)
                .onSubmit { store.submitOTP(code) }

            HStack(spacing: 24) {
                ConnectButton(title: "Подтвердить") {
                    store.submitOTP(code)
                }
                .disabled(store.isBusy)

                Button("Отправить код повторно") {
                    store.submitPhone(phone)
                }
                .buttonStyle(.bordered)

                Button("Войти с другим номером") {
                    store.backToPhone()
                    step = .phone
                }
                .buttonStyle(.bordered)
            }

            if let error = store.errorText, !error.isEmpty {
                ScreenState(kind: .error(error)) {
                    store.submitOTP(code)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 4. Загрузка (loadingNotice: круги + прелоадер + спиннер)

    private var loading: some View {
        VStack(spacing: 28) {
            ZStack {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 220))
                    .foregroundStyle(Theme.accent.opacity(0.25))
                    .rotationEffect(.degrees(-12))
                    .focusable(true)
                Image(systemName: "circle.dashed")
                    .font(.system(size: 160))
                    .foregroundStyle(Theme.link.opacity(0.25))
                    .rotationEffect(.degrees(24))
                    .focusable(true)
                ProgressView()
                    .scaleEffect(2.2)
            }
            Text(store.statusText.isEmpty ? "Входим…" : store.statusText)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .focusable(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}