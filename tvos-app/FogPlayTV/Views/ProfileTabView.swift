import SwiftUI
import FogPlayCore

/// Вкладка «Профиль»: номер, выход и диагностика (журнал).
///
/// Тексты — контент (материалы, не стекло); «Выйти из аккаунта» и
/// «Журнал» — функциональные кнопки, стекло даёт система при фокусе,
/// вручную его не добавляем (`liquid-glass`).
///
/// `.focusable(true)` на текстах оставлен: иначе ScrollView на tvOS
/// не скроллится (FOCUS-03/06).
struct ProfileTabView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Design.gridSpacing) {
                HStack(spacing: Design.gridSpacing) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Профиль")
                            .font(Design.screenTitle)
                            .bold()
                            .focusable(true)
                        Text(controller.phoneNumber.isEmpty
                             ? "номер не сохранён"
                             : "+\(controller.phoneNumber)")
                            .font(Design.cardTitle)
                            .foregroundStyle(.secondary)
                            .focusable(true)
                    }
                }

                HStack(spacing: Design.gridSpacing) {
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
                        .font(Design.secondary)
                        .foregroundStyle(.secondary)
                        .focusable(true)
                }
            }
            .padding(Design.safeInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showJournal) {
            LogJournalView()
                .environmentObject(controller)
        }
    }
}