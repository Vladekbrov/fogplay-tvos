import SwiftUI
import FogPlayCore

/// «Профиль»: номер телефона, версия сборки, выход и диагностика.
struct ProfileScreen: View {
    @EnvironmentObject private var store: SessionStore
    @State private var showJournal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                SectionHeader(title: "Профиль")

                VStack(alignment: .leading, spacing: 8) {
                    Text(store.phoneNumber.isEmpty ? "номер не сохранён" : "+\(store.phoneNumber)")
                        .font(Theme.cardTitle)
                    Text("Версия \(Bundle.appVersion)")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                }
                .focusable(true)

                HStack(spacing: 24) {
                    Button("Выйти из аккаунта") { store.logout() }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.destructive)

                    Button("Журнал") { showJournal = true }
                        .buttonStyle(.bordered)
                }

                if let url = store.logURL {
                    Text("Журнал диагностики: \(url)")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .focusable(true)
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Профиль")
        .sheet(isPresented: $showJournal) {
            JournalScreen()
                .environmentObject(store)
        }
    }
}

/// Журнал работы — читается прямо на телевизоре, если браузер не достаёт
/// до Apple TV (другая подсеть, изоляция клиентов).
struct JournalScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var entries: [LogEntry] = []
    @State private var onlyProblems = false

    private let visibleLimit = 400
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    private var visible: [LogEntry] {
        onlyProblems ? entries.filter { $0.level >= .warning } : entries
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    header
                    ForEach(Array(visible.enumerated()), id: \.offset) { _, entry in
                        row(entry)
                    }
                }
                .padding(.horizontal, Theme.safeInset)
                .padding(.vertical, 40)
            }
            .navigationTitle("Журнал")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(onlyProblems ? "Все записи" : "Только проблемы") {
                        onlyProblems.toggle()
                    }
                    Button("Обновить") { reload() }
                }
            }
        }
        .onAppear { reload() }
        .onReceive(timer) { _ in reload() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("FogPlayTV v\(Bundle.appVersion)")
            Text("Записей: \(entries.count) — новые сверху, обновление каждые 2 с")
                .foregroundStyle(Theme.textSecondary)
        }
        .font(Theme.secondary)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.time)
                .font(Theme.badge)
                .foregroundStyle(Theme.textSecondary)
            Text(entry.level.rawValue)
                .font(Theme.badge)
                .foregroundStyle(color(for: entry.level))
                .frame(width: 62, alignment: .leading)
            Text(entry.message)
                .font(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .error: return Theme.destructive
        case .warning: return Theme.warning
        case .info: return Theme.accent
        case .debug: return Theme.textSecondary
        }
    }

    private func reload() {
        entries = Array(AppLogger.shared.entries().suffix(visibleLimit).reversed())
    }
}