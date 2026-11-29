import SwiftUI

/// "Профиль" section: account info, journal sheet, logout.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    Text("Профиль")
                        .font(Theme.titleFont)
                        .foregroundStyle(Theme.primaryText)

                    profileCard

                    journalSection

                    logoutButton

                    Spacer(minLength: 0)
                }
                .padding(Theme.screenPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Профиль")
            .background {
                AppBackground()
            }
            .sheet(isPresented: $showJournal) {
                JournalScreen()
            }
        }
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Номер телефона")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)

            Text(controller.phoneNumber.isEmpty ? "Не указан" : controller.phoneNumber)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)

            Divider()
                .background(Theme.secondaryText.opacity(0.3))

            Text("Версия приложения")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)

            Text("\(controller.appVersion) (\(controller.appBuild))")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
        }
        .padding(Theme.spacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }

    private var journalSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            if let logURL = controller.logURL, !logURL.isEmpty {
                Text("Журнал событий")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)

                Text(logURL)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
            }

            SecondaryButton(action: {
                showJournal = true
            }) {
                Label("Журнал", systemImage: "doc.text")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
    }

    private var logoutButton: some View {
        DestructiveButton(action: {
            controller.logout()
        }) {
            Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
        }
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
}
