
import SwiftUI

/// The journal screen, displaying the application's log entries.
struct JournalScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var filterLevel: LogLevel = .debug
    @State private var logEntries: [LogEntry] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.spacing) {
                    ForEach(logEntries.filter { $0.level >= filterLevel }, id: \.id) { entry in
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(entry.time) [\(entry.level.rawValue.uppercased())] \(entry.category): \(entry.message)")
                                .font(Theme.caption)
                                .foregroundColor(entry.level.color)
                        }
                    }
                }
                .padding(Theme.safeAreaMargin)
            }
            .navigationTitle("Журнал")
            .toolbar {
                Button("Назад") {
                    dismiss()
                }
                Button("Выгрузить журнал") {
                    controller.uploadJournal()
                }
                Button("Проверить сервер") {
                    controller.testLogServer()
                }
                Button("Обновить") {
                    loadLogEntries()
                }
            }
        }
        .onAppear {
            loadLogEntries()
        }
    }

    private func loadLogEntries() {
        logEntries = AppLogger.shared.entries().reversed().prefix(400).reversed()
    }
}

extension LogLevel {
    var color: Color {
        switch self {
        case .debug: return .gray
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }
}
