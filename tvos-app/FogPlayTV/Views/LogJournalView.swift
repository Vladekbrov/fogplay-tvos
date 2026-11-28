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
struct LogJournalView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    @State private var entries: [LogEntry] = []
    @State private var onlyProblems = false
    /// Таймер живёт ровно пока показан экран: в отличие от
    /// `Timer.publish(...).autoconnect()` его можно погасить на `.onDisappear`.
    @State private var timer: Timer?

    /// Сколько свежих записей держим на экране.
    private let visibleLimit = 400
    /// Интервал обновления журнала на экране.
    private let refreshInterval: TimeInterval = 2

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
        .onAppear {
            reload()
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            self?.reload()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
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
                Text("Записей: \(entries.count) — новые сверху, обновление каждые \(Int(refreshInterval)) с")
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
        // Копирование 3000 записей на главной очереди стоит десятки
        // миллисекунд; берём только хвост, чтобы прокрутка не подтормаживала.
        let all = AppLogger.shared.entries()
        entries = Array(all.suffix(visibleLimit).reversed())
    }
}