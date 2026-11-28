import SwiftUI
import FogPlayCore

/// Вкладка «Профиль»: номер, выход и диагностика (журнал).
struct ProfileTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 24) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Профиль")
                            .font(.largeTitle)
                            .bold()
                            .focusable(true)
                        Text(controller.phoneNumber.isEmpty
                             ? "номер не сохранён"
                             : "+\(controller.phoneNumber)")
                            .font(.title)
                            .foregroundStyle(.secondary)
                            .focusable(true)
                    }
                }

                HStack(spacing: 20) {
                    Button("Выйти из аккаунта", role: .destructive) {
                        controller.logout()
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)

                    Button("Журнал") {
                        showJournal = true
                    }
                    .buttonStyle(.bordered)
                }

                if let url = controller.logURL {
                    Text("Журнал диагностики: \(url)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .focusable(true)
                }
            }
            .padding(60)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showJournal) {
            LogJournalView()
                .environmentObject(controller)
        }
    }
}