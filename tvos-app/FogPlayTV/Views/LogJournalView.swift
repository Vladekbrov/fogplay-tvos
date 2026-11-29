import SwiftUI
import Combine
import FogPlayCore

/// Полный журнал приложения на экране Apple TV.
///
/// Зачем: лог-сервер открывается в браузере, но браузер может не достучаться
/// до Apple TV (роутер с изоляцией клиентов, другая подсеть, VPN на телефоне).
/// Тогда журнал читают прямо на телевизоре — этот экран и есть резервный путь.
///
/// Журнал — кольцо на 3000 записей, но на экран их выводить нельзя: 3000
/// `.focusable()` строк вешают фокус-движок tvOS и роняют приложение.
/// Поэтому показываем только хвост, а полный текст уходит в выгрузку.
///
/// Типографика — токены `DS` (единая система), моноширинные цифры у числовых
/// колонок, чтобы строки не дёргались.
struct LogJournalView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    @State private var entries: [LogEntry] = []
    @State private var onlyProblems = false

    /// Сколько свежих записей держим на экране.
    private let visibleLimit = 400
    /// Интервал обновления журнала на экране.
    private let refreshInterval: TimeInterval = 2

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
                    }
                }
                .padding(.horizontal, DS.safeInset)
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
        .onAppear { reload() }
        .onReceive(timer) { _ in reload() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.sectionSpacing / 2) {
            Group {
                Text("FogPlayTV v\(controller.appVersion) (сборка \(controller.appBuild))")
                if let url = controller.logURL {
                    Text("Адрес журнала: \(url)")
                } else {
                    Text("Адрес журнала недоступен — сервер не поднялся")
                        .foregroundStyle(DS.destructive)
                }
                Text("Самопроверка: \(controller.logServerStatus)")
                    .foregroundStyle(controller.logServerStatus.hasPrefix("✓") ? DS.positive : DS.textSecondary)
                if !controller.journalUploadStatus.isEmpty {
                    Text("Выгрузка: \(controller.journalUploadStatus)")
                        .foregroundStyle(controller.journalUploadStatus.hasPrefix("ссылка") ? DS.positive : DS.textSecondary)
                }
                Text("Записей: \(entries.count) — новые сверху, обновление каждые \(Int(refreshInterval)) с")
                    .foregroundStyle(DS.textSecondary)
            }
            .font(DS.secondary.monosposed())
        }
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.time)
                .font(DS.badge.monosposed())
                .foregroundStyle(DS.textSecondary)
            Text(entry.level.rawValue)
                .font(DS.badge.monosposed())
                .foregroundStyle(color(for: entry.level))
                .frame(width: 62, alignment: .leading)
            Text(entry.category)
                .font(DS.badge.monosposed())
                .foregroundStyle(DS.textSecondary)
                .frame(width: 92, alignment: .leading)
            Text(entry.message)
                .font(DS.secondary.monosposed())
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .error: return DS.destructive
        case .warning: return DS.warning
        case .info: return DS.accent
        case .debug: return DS.textSecondary
        }
    }

    private func reload() {
        // Копирование 3000 записей на главной очереди стоит десятки
        // миллисекунд; берём только хвост, чтобы прокрутка не подтормаживала.
        let all = AppLogger.shared.entries()
        entries = Array(all.suffix(visibleLimit).reversed())
    }
}