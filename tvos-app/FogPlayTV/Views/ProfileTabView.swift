import SwiftUI
import FogPlayCore

/// Вкладка «Профиль»: номер, версия сборки, выход и диагностика (журнал).
///
/// Тексты — контент (материалы, не стекло); «Выйти из аккаунта» и «Журнал» —
/// кнопки: на tvOS стекло и масштаб при фокусе даёт система, вручную их туда
/// не добавляем (`liquid-glass`).
///
/// `.focusable(true)` на текстах оставлено: иначе ScrollView на tvOS
/// не скроллится (FOCUS-03/06).
struct ProfileTabView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var showJournal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.gridSpacing) {
                header
                details
                actions
            }
            .padding(.horizontal, DS.safeInset)
            .padding(.vertical, DS.safeInset / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showJournal) {
            LogJournalView()
                .environmentObject(controller)
        }
    }

    // MARK: - Номер

    private var header: some View {
        HStack(spacing: DS.gridSpacing) {
            Image(systemName: "person.crop.circle.fill")
                .font(DS.screenTitle)
                .imageScale(.large)
                .foregroundStyle(DS.accent)

            VStack(alignment: .leading, spacing: DS.gridSpacing / 2) {
                Text("Профиль")
                    .font(DS.screenTitle)
                    .bold()
                    .focusable(true)

                Text(phoneNumber)
                    .font(DS.cardTitle)
                    .foregroundStyle(.secondary)
                    .focusable(true)
            }
        }
    }

    // MARK: - Версия и адрес журнала

    private var details: some View {
        VStack(alignment: .leading, spacing: DS.gridSpacing / 2) {
            Text("Версия \(controller.appVersion) (сборка \(controller.appBuild))")
                .font(DS.secondary)
                .foregroundStyle(.secondary)
                .focusable(true)

            if let url = controller.logURL {
                Text("Журнал диагностики: \(url)")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
                    .focusable(true)
            }
        }
    }

    // MARK: - Действия

    private var actions: some View {
        HStack(spacing: DS.gridSpacing) {
            Button(role: .destructive) {
                controller.logout()
            } label: {
                Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .font(DS.body)

            Button {
                showJournal = true
            } label: {
                Label("Журнал", systemImage: "doc.text.fill")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .font(DS.body)
        }
    }

    private var phoneNumber: String {
        controller.phoneNumber.isEmpty ? "номер не сохранён" : "+\(controller.phoneNumber)"
    }
}