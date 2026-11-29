import SwiftUI

/// Screen shown while establishing a stream connection.
/// Displays status text and allows cancellation.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    var body: some View {
        VStack(spacing: 32) {
            // Logo / App name
            VStack(spacing: 8) {
                Text("FogPlay")
                    .font(.largeTitle)
                    .foregroundColor(Theme.mtsRed)
                
                Text("Подключение...")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
            }
            
            // Status and progress
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                    .scaleEffect(2.0)
                
                if controller.statusText.isEmpty {
                    Text("Ожидание соединения...")
                        .font(.title3)
                        .foregroundColor(Theme.textSecondary)
                } else {
                    Text(controller.statusText)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                }
            }
            
            // Cancel button
            Button("Отменить") {
                controller.stopStream()
            }
            .buttonStyle(CancelButtonStyle())
        }
        .padding(.horizontal, Theme.safeArea)
        .padding(.vertical, 40)
        .background {
            AppBackground()
        }
    }
}

struct CancelButtonStyle: ButtonStyle {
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
