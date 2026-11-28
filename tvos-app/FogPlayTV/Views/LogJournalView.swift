import SwiftUI
import Combine
import FogPlayCore

/// Полный журнал приложения на экране Apple TV.
///
/// Зачем: лог-сервер открывается в браузере, но браузер может не достучаться
/// до Apple TV (роутер с изоляцией клиентов, другая подсеть, VPN на телефоне).
/// Тогда журнал читают прямо на телевизоре — этот экран и есть резервный путь.
struct LogJournalView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    @State private var entries: [LogEntry] = []
    @State private var onlyProblems = false

    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    private var visible: [LogEntry] {
        onlyProblems ? entries.filter { $0.level >= .warning } : entries
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    header
                    ForEach(visible) { entry in
                        row(entry)
                            .focusable(true)
                    }
                }
                .padding(.horizontal, 60)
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
                    Button("Выгрузить журнал") { controller.uploadJournal() }
                    Button("Проверить сервер") { controller.testLogServer() }
                    Button("Обновить") { reload() }
                }
            }
        }
        .onAppear(perform: reload)
        .onReceive(timer) { _ in reload() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                Text("FogPlayTV v\(controller.appVersion) (сборка \(controller.appBuild))")
                if let url = controller.logURL {
                    Text("Адрес журнала: \(url)")
                } else {
                    Text("Адрес журнала недоступен — сервер не поднялся")
                        .foregroundStyle(.red)
                }
                Text("Самопроверка: \(controller.logServerStatus)")
                    .foregroundStyle(controller.logServerStatus.hasPrefix("✓") ? .green : .secondary)
                if !controller.journalUploadStatus.isEmpty {
                    Text("Выгрузка: \(controller.journalUploadStatus)")
                        .foregroundStyle(controller.journalUploadStatus.hasPrefix("ссылка") ? .green : .secondary)
                }
                Text("Записей: \(entries.count) — новые сверху, обновление каждые 2 с")
                    .foregroundStyle(.secondary)
            }
            .font(.callout.monospaced())
        }
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.time)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text(entry.level.rawValue)
                .font(.caption.monospaced().weight(.semibold))
                .foregroundStyle(color(for: entry.level))
                .frame(width: 62, alignment: .leading)
            Text(entry.category)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)
            Text(entry.message)
                .font(.callout.monospaced())
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .error: return .red
        case .warning: return .orange
        case .info: return .blue
        case .debug: return .gray
        }
    }

    private func reload() {
        entries = AppLogger.shared.entries().reversed()
    }
}