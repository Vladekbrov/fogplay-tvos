import SwiftUI

/// Authentication screen for phone login and SMS verification.
/// Two stages: phone input (.login) and OTP code input (.otp).
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var phoneNumber = ""
    @State private var otpCode = ""
    @State private var errorMessage: String?
    @State private var showError = false
    
    var body: some View {
        VStack(spacing: 32) {
            // Logo / App name
            VStack(spacing: 8) {
                Text("FogPlay")
                    .font(.largeTitle)
                    .foregroundColor(Theme.mtsRed)
                
                Text("MTS Cloud Gaming")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
            }
            
            // Form content based on phase
            Group {
                if controller.phase == .login {
                    phoneInputSection
                } else if controller.phase == .otp(let phone) {
                    otpInputSection(phone: phone)
                }
            }
            
            // Error message
            if showError, let error = errorMessage {
                ErrorStateView(message: error) {
                    showError = false
                    errorMessage = nil
                }
            }
        }
        .padding(.horizontal, Theme.safeArea)
        .padding(.vertical, 40)
        .background {
            AppBackground()
        }
        .onAppear {
            // Auto-focus on phone field when appearing
            DispatchQueue.main.async {
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
            }
        }
        .onChange(of: controller.errorText) { newError in
            if let error = newError {
                errorMessage = error
                showError = true
            }
        }
    }
    
    // MARK: - Phone Input Section
    
    private var phoneInputSection: some View {
        VStack(spacing: 16) {
            Text("Введите номер телефона")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            TextField("79XXXXXXXXX", text: $phoneNumber)
                .keyboardType(.phonePad)
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(Theme.padding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Color.white.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
                .textContentType(.telephoneNumber)
                .focused(true)
            
            AppButton(title: "Отправить код") {
                submitPhone()
            }
            .disabled(phoneNumber.isEmpty || controller.isBusy)
        }
    }
    
    // MARK: - OTP Input Section
    
    private var otpInputSection: some View {
        let phone = extractPhoneFromOTPPhase()
        
        return VStack(spacing: 16) {
            Text("Введите код из SMS")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            Text("Код отправлен на \(phone)")
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
            
            SecureField("••••••", text: $otpCode)
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(Theme.padding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Color.white.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
                .textContentType(.oneTimeCode)
                .focused(true)
            
            HStack(spacing: 16) {
                AppButton(title: "Назад") {
                    controller.backToPhone()
                }
                
                AppButton(title: "Подтвердить") {
                    submitOTP()
                }
                .disabled(otpCode.isEmpty || controller.isBusy)
            }
        }
    }
    
    // MARK: - Actions
    
    private func submitPhone() {
        controller.submitPhone(phoneNumber)
    }
    
    private func submitOTP() {
        controller.submitOTP(otpCode)
    }
    
    private func extractPhoneFromOTPPhase() -> String {
        // Extract phone from OTP phase - we need to handle this differently
        // Since we don't have direct access, we'll use a different approach
        return phoneNumber // Fallback to stored value
    }
}

// MARK: - Preview
struct AuthScreen_Previews: PreviewProvider {
    static var previews: some View {
        AuthScreen()
            .environmentObject(SessionController())
    }
}
