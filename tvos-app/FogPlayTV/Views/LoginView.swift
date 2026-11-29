import SwiftUI

/// Экран авторизации: телефон → SMS-код.
///
/// Оформление приведено к дизайн-системе: фон — общий `AppBackground` (как у
/// всех экранов), типографика — только токены `DS`, действия — `ActionButton`,
/// ошибка — единый `ScreenStateView`. Стартовый фокус на поле ввода (FOCUS-06).
struct LoginView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var phone: String = "79"
    @State private var code: String = ""
    @FocusState private var field: Field?

    private enum Field {
        case phone
        case code
    }

    private var isOTPStage: Bool {
        if case .otp = controller.phase { return true }
        return false
    }

    private var subtitle: String {
        isOTPStage ? "Введите код из SMS" : "Войдите по номеру МТС"
    }

    var body: some View {
        VStack(spacing: DS.gridSpacing) {
            VStack(spacing: DS.sectionSpacing) {
                Text("FogPlay")
                    .font(DS.display)
                    .bold()
                    .focusable(true)
                Text(subtitle)
                    .font(DS.body)
                    .foregroundStyle(DS.textSecondary)
                    .focusable(true)
            }

            content

            if let error = controller.errorText, !error.isEmpty {
                ScreenStateView(.error(error)) {
                    isOTPStage ? controller.submitOTP(code) : controller.submitPhone(phone)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(DS.safeInset)
        .background { AppBackground() }
        .onAppear { field = isOTPStage ? .code : .phone }
        .onChange(of: controller.phase) { _ in
            field = isOTPStage ? .code : .phone
        }
    }

    @ViewBuilder
    private var content: some View {
        if isOTPStage {
            VStack(spacing: DS.gridSpacing) {
                SecureField("Код из SMS", text: $code)
                    .focused($field, equals: .code)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { controller.submitOTP(code) }

                HStack(spacing: DS.gridSpacing) {
                    ActionButton("Подтвердить", symbol: "checkmark.circle", style: .prominent) {
                        controller.submitOTP(code)
                    }
                    .disabled(controller.isBusy)

                    ActionButton("Другой номер", symbol: "arrow.left", style: .plain) {
                        controller.backToPhone()
                    }
                    .disabled(controller.isBusy)
                }
            }
        } else {
            VStack(spacing: DS.gridSpacing) {
                TextField("Номер телефона", text: $phone)
                    .focused($field, equals: .phone)
                    .textContentType(.telephoneNumber)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { controller.submitPhone(phone) }

                ActionButton("Получить код", symbol: "message.circle", style: .prominent) {
                    controller.submitPhone(phone)
                }
                .disabled(controller.isBusy)

                Text("Порт для tvOS. Протокол и ограничения — в README.")
                    .font(DS.secondary)
                    .foregroundStyle(DS.textSecondary)
                    .focusable(true)
            }
        }
    }
}