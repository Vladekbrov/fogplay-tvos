import SwiftUI

/// Log journal: entries tail, level colours, problem filter, toolbar actions.
struct JournalScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    @State private var problemsOnly = false

    private var entries: [LogEntry] {
        let all = AppLogger.shared.entries()
        let tail = Array(all.suffix(400).reversed())
        if problemsOnly {
            return tail.filter { $0.level >= .warning }
        }
        return tail
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Toggle("Только проблемы", isOn: $problemsOnly)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
                    .padding(.horizontal, Theme.screenPadding)

                ScrollView {
                    if entries.isEmpty {
                        ScreenState(
                            kind: .empty(
                                title: "Записей нет",
                                message: "Журнал пуст."
                            ),
                            retryAction: nil
                        )
                        .padding(Theme.screenPadding)
                    } else {
                        LazyVStack(spacing: Theme.smallSpacing) {
                            ForEach(entries) { entry in
                                journalRow(entry)
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Журнал")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Назад") {
                        dismiss()
                    }
                    .focusableStyle()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        controller.uploadJournal()
                    } label: {
                        Label("Выгрузить журнал", systemImage: "square.and.arrow.up")
                    }
                    .focusableStyle()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        controller.testLogServer()
                    } label: {
                        Label("Проверить сервер", systemImage: "server")
                    }
                    .focusableStyle()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        // refresh handled by state re-evaluation
                    } label: {
                        Label("Обновить", systemImage: "arrow.clockwise")
                    }
                    .focusableStyle()
                }
            }
            .background {
                AppBackground()
            }
        }
    }

    @ViewBuilder
    private func journalRow(_ entry: LogEntry) -> some View {
        HStack(spacing: Theme.smallSpacing) {
            Image(systemName: levelIcon(entry.level))
                .font(Theme.bodyFont)
                .foregroundStyle(levelColor(entry.level))

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.time)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.tertiaryText)

                HStack(spacing: Theme.smallSpacing / 2) {
                    Text(levelText(entry.level))
                        .font(Theme.captionFont)
                        .foregroundStyle(levelColor(entry.level))
                    Text(entry.category)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.secondaryText)
                }

                Text(entry.message)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(3)
            }

            Spacer(minLength: 0)
        }
        .padding(Theme.smallSpacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }

    private func levelIcon(_ level: LogLevel) -> String {
        switch level {
        case .debug: return "circle"
        case .info: return "info.circle"
        case .warning: return "exclamationmark.triangle"
        case .error: return "xmark.circle"
        }
    }

    private func levelText(_ level: LogLevel) -> String {
        switch level {
        case .debug: return "ОТЛАДКА"
        case .info: return "ИНФО"
        case .warning: return "ПРЕДУПРЕЖДЕНИЕ"
        case .error: return "ОШИБКА"
        }
    }

    private func levelColor(_ level: LogLevel) -> Color {
        switch level {
        case .debug: return Theme.tertiaryText
        case .info: return Theme.primaryText
        case .warning: return Theme.accent
        case .error: return Theme.error
        }
    }
}
