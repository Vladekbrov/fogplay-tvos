import SwiftUI

/// Journal screen — log entries with filter, export, and server test.
public struct JournalScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    @State private var showWarningsOnly = false
    @State private var isUploading = false
    @State private var isTesting = false
    @State private var uploadResult: String?
    @State private var testResult: String?

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Filter bar
            HStack {
                Toggle("Только проблемы", isOn: $showWarningsOnly)
                    .toggleStyle(.switch)
                    .font(Theme.Font.headline)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Spacer()
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.md)
            .background(Theme.Color.backgroundSecondary)

            // Log list
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    ForEach(filteredEntries) { entry in
                        LogEntryRow(entry: entry)
                    }
                }
                .padding(.horizontal, Theme.safeInset)
                .padding(.vertical, Theme.Spacing.lg)
            }
        }
        .navigationTitle("Журнал")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Назад") { dismiss() }
                    .fogSecondaryButtonStyle()
                    .controlSize(.large)
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: Theme.Spacing.sm) {
                    Button("Выгрузить журнал") {
                        uploadJournal()
                    }
                    .fogSecondaryButtonStyle()
                    .controlSize(.large)
                    .disabled(isUploading)

                    Button("Проверить сервер") {
                        testLogServer()
                    }
                    .fogSecondaryButtonStyle()
                    .controlSize(.large)
                    .disabled(isTesting)

                    Button("Обновить", systemImage: "arrow.clockwise") { }
                        .fogSecondaryButtonStyle()
                        .controlSize(.large)
                }
            }
        }
        .background { AppBackground() }
        .alert("Результат", isPresented: Binding(
            get: { uploadResult != nil || testResult != nil },
            set: { if !$0 { uploadResult = nil; testResult = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(uploadResult ?? testResult ?? "")
        }
    }

    private var filteredEntries: [LogEntry] {
        let entries = AppLogger.shared.entries()
        let filtered = showWarningsOnly ? entries.filter { $0.level >= .warning } : entries
        return Array(filtered.suffix(400).reversed())
    }

    private func uploadJournal() {
        isUploading = true
        controller.uploadJournal()
        // Simulate async completion - in real app this would be a callback
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isUploading = false
            uploadResult = controller.journalUploadStatus.isEmpty ? "Журнал выгружен" : controller.journalUploadStatus
        }
    }

    private func testLogServer() {
        isTesting = true
        controller.testLogServer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isTesting = false
            testResult = controller.logServerStatus.isEmpty ? "Сервер доступен" : controller.logServerStatus
        }
    }
}

// MARK: - Log Entry Row
private struct LogEntryRow: View {
    let entry: LogEntry

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            // Level indicator
            Circle()
                .fill(levelColor)
                .frame(width: 10, height: 10)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(entry.time, style: .time)
                        .font(Theme.Font.caption1.monospacedDigit())
                        .foregroundStyle(Theme.Color.contentTertiary)

                    Text(entry.level.rawValue.uppercased())
                        .font(Theme.Font.caption1.monospacedDigit().bold())
                        .foregroundStyle(levelColor)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(levelColor.opacity(0.15))
                        )

                    Text(entry.category)
                        .font(Theme.Font.caption1)
                        .foregroundStyle(Theme.Color.contentSecondary)
                }

                Text(entry.message)
                    .font(Theme.Font.callout)
                    .foregroundStyle(Theme.Color.contentPrimary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.md)
        .fogCardBackground()
    }

    private var levelColor: Color {
        switch entry.level {
        case .debug: return Theme.Color.contentTertiary
        case .info: return Theme.Color.info
        case .warning: return Theme.Color.warning
        case .error: return Theme.Color.error
        }
    }
}
