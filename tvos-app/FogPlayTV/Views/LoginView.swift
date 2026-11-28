import SwiftUI

/// Экран авторизации: телефон → SMS-код (`POST /api/login/mts-phone/`,
/// `POST /api/login/mts-otp/`).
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
        ZStack {
            LinearGradient(
                colors: [Color.black, Color.indigo.opacity(0.55), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 40) {
                VStack(spacing: 10) {
                    Text("FogPlay")
                        .font(.system(size: 76, weight: .bold, design: .rounded))
                    Text(subtitle)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                content

                if let error = controller.errorText {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 720)
                }
            }
            .padding(80)
        }
        .onAppear {
            field = isOTPStage ? .code : .phone
        }
        .onChange(of: controller.phase) { newValue in
            field = isOTPStage ? .code : .phone
        }
    }

    @ViewBuilder
    private var content: some View {
        if isOTPStage {
            VStack(spacing: 28) {
                SecureField("Код из SMS", text: $code)
                    .focused($field, equals: .code)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { controller.submitOTP(code) }

                HStack(spacing: 24) {
                    Button("Подтвердить") { controller.submitOTP(code) }
                        .disabled(controller.isBusy)
                    Button("Другой номер") { controller.backToPhone() }
                        .disabled(controller.isBusy)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
        } else {
            VStack(spacing: 28) {
                TextField("Номер телефона", text: $phone)
                    .focused($field, equals: .phone)
                    .textContentType(.telephoneNumber)
                    .frame(width: 640, height: 64)
                    .submitLabel(.continue)
                    .onSubmit { controller.submitPhone(phone) }

                Button("Получить код") { controller.submitPhone(phone) }
                    .disabled(controller.isBusy)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)

                Text("Порт для tvOS. Протокол и ограничения — в README.")
                    .font(Design.secondary)
                    .foregroundStyle(.secondary)
            }
        }
    }
}