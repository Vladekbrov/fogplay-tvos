import SwiftUI

/// Active sessions screen showing running game sessions.
/// Allows freeing up sessions by finishing them.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var isRefreshing = false
    @State private var selectedSession: FogplaySession?
    @State private var showConfirmAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Компьютеры")
                    .font(.largeTitle)
                    .foregroundColor(Theme.textPrimary)
                
                Spacer()
                
                Button(action: refresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                }
                .disabled(isRefreshing)
                .accessibilityLabel("Обновить сессии")
            }
            .padding(Theme.padding)
            
            // Sessions list
            if controller.activeSessions.isEmpty {
                EmptyStateView(
                    message: "Нет активных сессий",
                    systemImage: "play.fill"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(controller.activeSessions) { session in
                            ActiveSessionRow(
                                session: session,
                                game: getGameForSession(session)
                            ) {
                                selectedSession = session
                                showConfirmAlert = true
                            }
                        }
                    }
                    .padding(.horizontal, Theme.padding)
                    .padding(.vertical, Theme.padding)
                }
            }
        }
        .background {
            AppBackground()
        }
        .onAppear {
            controller.refreshActiveSessions()
        }
        .alert("Освободить сессию?", isPresented: $showConfirmAlert) {
            Button("Отмена", role: .cancel) { }
            Button("Освободить", role: .destructive) {
                if let session = selectedSession {
                    controller.finishActiveSession(hash: session.hash)
                }
            }
        } message: {
            Text("Сессия будет завершена и сервер освобожден")
        }
    }
    
    private func refresh() {
        isRefreshing = true
        controller.refreshActiveSessions()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isRefreshing = false
        }
    }
    
    private func getGameForSession(_ session: FogplaySession) -> FogplayGame {
        // Return a placeholder game - in real implementation this would
        // need to map sessions to games
        return FogplayGame(
            id: 0,
            name: "Игра",
            minPrice: nil,
            description: nil,
            images: [],
            metacriticScore: nil,
            gamepad: nil,
            savesOnline: nil
        )
    }
}

// MARK: - Active Session Row
struct ActiveSessionRow: View {
    let session: FogplaySession
    let game: FogplayGame
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(game.name)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text("Сессия: \(session.hash)")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.red)
                    .accessibilityLabel("Освободить")
            }
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .buttonStyle(ActiveSessionStyle())
    }
}

struct ActiveSessionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}
