import SwiftUI

/// Computers screen — "Компьютеры" tab.
/// Shows active sessions with "Освободить" and refresh button.
public struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.activeSessions.isEmpty && !hasLoaded {
                LoadingView("Загрузка сессий…")
            } else if let error = controller.errorText, controller.activeSessions.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.refreshActiveSessions()
                }
            } else if controller.activeSessions.isEmpty {
                EmptyView(
                    systemImage: "server.rack",
                    title: "Нет активных сессий",
                    subtitle: "Когда вы запустите игру, сессия появится здесь.",
                    actionLabel: "Обновить",
                    action: { controller.refreshActiveSessions() }
                )
            } else {
                sessionsList
            }
        }
        .navigationTitle("Компьютеры")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.refreshActiveSessions()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .background { AppBackground() }
        .onAppear {
            if !hasLoaded {
                controller.refreshActiveSessions()
                hasLoaded = true
            }
        }
    }

    private var sessionsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: Theme.Spacing.md) {
                ForEach(controller.activeSessions) { session in
                    ActiveSessionRow(session) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
    }
}
