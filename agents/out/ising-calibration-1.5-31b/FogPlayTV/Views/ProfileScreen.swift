
import SwiftUI

/// The profile screen, displaying user information and providing access to the journal.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Text("Профиль")
                    .font(Theme.largeTitle)
                    .foregroundColor(.white)
                Text("Номер телефона: \(controller.phoneNumber)")
                    .font(Theme.body)
                    .foregroundColor(Theme.secondaryText)
                Text("Версия: \(controller.appVersion) (build \(controller.appBuild))")
                    .font(Theme.caption)
                    .foregroundColor(Theme.secondaryText)
                if let logURL = controller.logURL {
                    Text("URL журнала: \(logURL)")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
                Button("Журнал") {
                    showJournal = true
                }
                .buttonStyle(.bordered)
                Button("Выйти из аккаунта", role: .destructive) {
                    controller.logout()
                }
                .buttonStyle(.bordered)
            }
            .padding(Theme.safeAreaMargin)
            .sheet(isPresented: $showJournal) {
                JournalScreen()
            }
        }
    }
}
