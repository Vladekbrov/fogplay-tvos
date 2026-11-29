import SwiftUI

/// Log journal screen showing application logs with filtering and export.
struct JournalScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var showOnlyProblems = false
    @State private var isUploading = false
    @State private var isTesting = false
    @State private var errorMessage: String?
    
    private let maxEntries = 400
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter toggle
                Toggle("Только проблемы", isOn: $showOnlyProblems)
                    .padding(Theme.padding)
                    .toggleStyle(SwitchToggleStyle(tint: Theme.mtsRed))
                
                // Log entries
                if controller.journalUploadStatus.isEmpty && isUploading == false {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(filteredEntries, id: \.id) { entry in
                                LogEntryRow(entry: entry)
                            }
                        }
                        .padding(.horizontal, Theme.padding)
                    }
                } else if isUploading {
                    VStack {
                        ProgressView("Загрузка журнала...")
                            .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                        
                        Text(controller.journalUploadStatus)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                    .padding()
                } else if let error = errorMessage {
                    ErrorStateView(message: error) {
                        errorMessage = nil
                    }
                }
            }
            .navigationTitle("Журнал")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Назад") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button("Выгрузить") {
                            uploadJournal()
                        }
                        .disabled(isUploading)
                        
                        Button("Проверить сервер") {
                            testLogServer()
                        }
                        .disabled(isTesting)
                        
                        Button("Обновить") {
                            // Refresh is handled by parent
                        }
                    }
                }
            }
            .background {
                AppBackground()
            }
        }
    }
    
    private var filteredEntries: [LogEntry] {
        let allEntries = AppLogger.shared.entries()
            .sorted { $0.time > $1.time }
            .prefix(maxEntries)
        
        if showOnlyProblems {
            return allEntries.filter { $0.level == .warning || $0.level == .error }
        }
        return Array(allEntries)
    }
    
    private func uploadJournal() {
        isUploading = true
        controller.uploadJournal()
        
        // Monitor status
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            isUploading = false
        }
    }
    
    private func testLogServer() {
        isTesting = true
        controller.testLogServer()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            isTesting = false
        }
    }
}

// MARK: - Log Entry Row

struct LogEntryRow: View {
    let entry: LogEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                LevelBadge(level: entry.level)
                
                Text(entry.time, style: .time)
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                
                Text(entry.category)
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
            }
            
            Text(entry.message)
                .font(.caption)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(2)
        }
        .padding(Theme.padding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.03))
        )
    }
}

struct LevelBadge: View {
    let level: LogLevel
    
    private var levelColor: Color {
        switch level {
        case .debug: return .blue
        case .info: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
    
    private var levelText: String {
        switch level {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .warning: return "WARN"
        case .error: return "ERROR"
        }
    }
    
    var body: some View {
        Text(levelText)
            .font(.caption2)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(levelColor)
            )
    }
}
