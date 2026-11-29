
import SwiftUI

/// The computers screen, displaying active sessions and allowing for their termination.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        NavigationStack {
            ScrollView {
                if controller.activeSessions.isEmpty {
                    ScreenState(state: .empty(message: "Нет активных сессий"), retryAction: nil)
                } else {
                    VStack(alignment: .leading, spacing: Theme.spacing) {
                        Text("Активные сессии")
                            .font(Theme.body)
                            .foregroundColor(.white)
                        ForEach(controller.activeSessions, id: \.hash) { session in
                            HStack {
                                Text(session.computerName ?? "Неизвестно")
                                    .font(Theme.caption)
                                    .foregroundColor(Theme.secondaryText)
                                Spacer()
                                Button("Освободить") {
                                    controller.finishActiveSession(hash: session.hash)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(Theme.safeAreaMargin)
                }
            }
            .navigationTitle("Компьютеры")
            .toolbar {
                Button(action: {
                    controller.refreshActiveSessions()
                }) {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
    }
}
