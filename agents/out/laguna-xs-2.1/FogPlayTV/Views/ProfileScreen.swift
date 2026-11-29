import SwiftUI

/// User profile screen with account info, journal access, and logout.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var showJournal = false
    @State private var showLogoutAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                Text("Профиль")
                    .font(.largeTitle)
                    .foregroundColor(Theme.textPrimary)
            }
            .padding(.vertical, 40)
            
            // Account info
            VStack(alignment: .leading, spacing: 16) {
                InfoRow(label: "Телефон", value: controller.phoneNumber)
                
                InfoRow(label: "Версия", value: controller.appVersion)
                
                InfoRow(label: "Сборка", value: controller.appBuild)
                
                // Journal URL if present
                if let logURL = controller.logURL {
                    InfoRow(label: "Журнал", value: logURL)
                }
            }
            .padding(.horizontal, Theme.padding)
            .padding(.vertical, Theme.padding)
            
            Spacer()
            
            // Actions
            VStack(spacing: 12) {
                Button("Журнал") {
                    showJournal = true
                }
                .buttonStyle(ProfileButtonStyle())
                
                Button("Выйти из аккаунта") {
                    showLogoutAlert = true
                }
                .buttonStyle(LogoutButtonStyle())
            }
            .padding(.horizontal, Theme.padding)
            .padding(.bottom, Theme.padding)
        }
        .background {
            AppBackground()
        }
        .sheet(isPresented: $showJournal) {
            JournalScreen()
                .environmentObject(controller)
        }
        .alert("Выйти из аккаунта?", isPresented: $showLogoutAlert) {
            Button("Отмена", role: .cancel) { }
            Button("Выйти", role: .destructive) {
                controller.logout()
            }
        } message: {
            Text("Вы уверены, что хотите выйти из аккаунта?")
        }
    }
}

// MARK: - Supporting Views

struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label + ":")
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
            
            Spacer()
            
            Text(value)
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
        }
        .padding(.vertical, 8)
    }
}

struct ProfileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

struct LogoutButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.red.opacity(0.2))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.red, lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}
