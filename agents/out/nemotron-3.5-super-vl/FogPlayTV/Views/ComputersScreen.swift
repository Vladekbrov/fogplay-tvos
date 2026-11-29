import SwiftUI

/// "Компьютеры" section: active sessions with release and refresh.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        NavigationStack {
            Group {
                if controller.isBusy && controller.activeSessions.isEmpty {
                    ScreenState(kind: .loading, retryAction: nil)
                } else if let error = controller.errorText, !error.isEmpty {
                    ScreenState(kind: .error(message: error), retryAction: {
                        controller.refreshActiveSessions()
                    })
                } else if controller.activeSessions.isEmpty {
                    ScreenState(
                        kind: .empty(
                            title: "Нет активных сессий",
                            message: "Вы не запускали игры на удалённых компьютерах."
                        ),
                        retryAction: {
                            controller.refreshActiveSessions()
                        }
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: Theme.smallSpacing) {
                            ForEach(controller.activeSessions) { session in
                                activeSessionRow(session)
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                }
            }
            .navigationTitle("Компьютеры")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        controller.refreshActiveSessions()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .focusableStyle()
                }
            }
            .background {
                AppBackground()
            }
            .onAppear {
                controller.refreshActiveSessions()
            }
        }
    }

    @ViewBuilder
    private func activeSessionRow(_ session: FogplaySession) -> some View {
        HStack {
            Text(session.computerName ?? "Компьютер")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)

            Spacer(minLength: 0)

            DestructiveButton(action: {
                controller.finishActiveSession(hash: session.hash)
            }) {
                Text("Освободить")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.spacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
}
