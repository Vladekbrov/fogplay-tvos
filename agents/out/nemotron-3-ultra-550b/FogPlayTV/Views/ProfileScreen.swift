import SwiftUI

/// Profile screen — "Профиль" tab.
/// Shows phone, version, journal link, logout button.
public struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                // Account info card
                VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                    Text("Аккаунт")
                        .font(Theme.Font.title3)
                        .foregroundStyle(Theme.Color.contentPrimary)

                    InfoRow(label: "Телефон", value: formattedPhone)
                    InfoRow(label: "Версия", value: "\(controller.appVersion) (\(controller.appBuild))")

                    if let logURL = controller.logURL, !logURL.isEmpty {
                        InfoRow(label: "Журнал", value: logURL, isLink: true)
                    }
                }
                .padding(Theme.Spacing.lg)
                .fogCardBackground()

                // Journal button
                Button("Открыть журнал", systemImage: "doc.text.magnifyingglass") {
                    showJournal = true
                }
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)

                Spacer(minLength: Theme.Spacing.xxxl)

                // Logout button
                Button(role: .destructive) {
                    controller.logout()
                } label: {
                    Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(Theme.Font.headline)
                        .frame(maxWidth: .infinity, minHeight: Theme.minFocusHeight)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Theme.Color.error)
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.large)
        .background { AppBackground() }
        .sheet(isPresented: $showJournal) {
            NavigationStack {
                JournalScreen()
            }
        }
    }

    private var formattedPhone: String {
        let phone = controller.phoneNumber
        guard phone.count == 11 else { return phone }
        return "+7 (\(phone.dropFirst().prefix(3))) \(phone.dropFirst(4).prefix(3))-\(phone.dropFirst(7).prefix(2))-\(phone.dropFirst(9).prefix(2))"
    }
}

// MARK: - Info Row
private struct InfoRow: View {
    let label: String
    let value: String
    var isLink: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Text(label)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Color.contentSecondary)
                .frame(width: 120, alignment: .leading)

            if isLink {
                Text(value)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.brand)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(value)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentPrimary)
            }
            Spacer()
        }
    }
}
