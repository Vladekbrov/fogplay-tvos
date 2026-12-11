import SwiftUI
import FogPlayCore

/// «Профиль» — по концепту GigaStudio (`profile-screen.tsx`): аватар и
/// имя, плашка подписки, список настроек, поддержка и выход.
struct ProfileScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var showJournal = false
    @State private var showSessions = false
    @State private var note: String?

    private let settings: [(symbol: String, label: String, value: String)] = [
        ("rectangle.and.paperclip", "Качество стрима", "4K HDR"),
        ("globe", "Регион подключения", "Москва"),
        ("gamecontroller", "Подключённые устройства", "1"),
        ("creditcard", "Способ оплаты", "•• 4276"),
        ("bell", "Уведомления", "Вкл")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    identity
                    subscription
                    settingsList
                    actionsList
                }
                .padding(.bottom, 120)
            }
            .background(Color.clear)
            .navigationTitle("Профиль")
            .alert("Настройки", isPresented: Binding(
                get: { note != nil },
                set: { if !$0 { note = nil } }
            )) {
                Button("Понятно", role: .cancel) { note = nil }
            } message: {
                Text(note ?? "")
            }
            .sheet(isPresented: $showJournal) {
                JournalScreen()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showSessions) {
                SessionsScreen()
                    .environmentObject(store)
            }
        }
        .task { await store.refreshActiveSessions() }
    }

    // MARK: - Заголовок и личность

    private var header: some View {
        Text("Профиль")
            .font(Theme.screenTitle)
            .tracking(-0.5)
            .foregroundStyle(.white)
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 60)
            .padding(.bottom, 16)
    }

    private var identity: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Theme.tint.opacity(0.35))

            HStack(spacing: 6) {
                Text(store.phoneNumber.isEmpty ? "Гость" : "+\(store.phoneNumber)")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.tint)
            }

            Text("FogPlay для iOS · v\(Bundle.appVersion)")
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 24)
    }

    // MARK: - Подписка

    private var subscription: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Подписка")
                .font(Theme.bodyMedium)
                .foregroundStyle(Color.white.opacity(0.75))
            Text("FogPlay Pro")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            Text("Поминутная оплата · от \(PriceFormat.perHour(minPrice))")
                .font(Theme.bodyMedium)
                .foregroundStyle(Color.white.opacity(0.75))

            HStack(spacing: 10) {
                Button {} label: {
                    Text("Управлять")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.tint)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {} label: {
                    Text("История")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.20), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Theme.iosIndigo, Theme.tint],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous)
        )
        .padding(.horizontal, Theme.gutter)
    }

    private var minPrice: Double {
        store.games.compactMap(\.minPrice).min() ?? 35
    }

    // MARK: - Настройки

    private var settingsList: some View {
        GroupedList {
            ForEach(Array(settings.enumerated()), id: \.offset) { index, item in
                SettingsRow(symbol: item.symbol, label: item.label, value: item.value) {
                    note = "\(item.label): \(item.value)"
                }
                if index < settings.count - 1 {
                    Divider().background(Theme.separator)
                }
            }
        }
        .padding(.top, 24)
    }

    private var actionsList: some View {
        GroupedList {
            SettingsRow(symbol: "clock.arrow.circlepath", label: "Активные сессии", value: nil) {
                showSessions = true
            }
            Divider().background(Theme.separator)
            SettingsRow(symbol: "wrench.and.screwdriver", label: "Журнал", value: nil) {
                showJournal = true
            }
            Divider().background(Theme.separator)
            SettingsRow(symbol: "headphones", label: "Поддержка", value: nil) {
                note = "Поддержка: t.me/FogplaySupportBot"
            }
            Divider().background(Theme.separator)
            SettingsRow(symbol: "rectangle.portrait.and.arrow.right", label: "Выйти",
                        iconColor: Theme.iosRed, textColor: Theme.iosRed, value: nil) {
                store.logout()
            }
        }
        .padding(.top, 20)
    }
}

/// Журнал работы — читается прямо на телефоне.
struct JournalScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var entries: [LogEntry] = []
    @State private var onlyProblems = false
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    private var visible: [LogEntry] {
        onlyProblems ? entries.filter { $0.level >= .warning } : entries
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(visible.enumerated()), id: \.offset) { _, entry in
                    HStack(alignment: .top, spacing: 8) {
                        Text(entry.time)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.labelSecondary)
                        Text(entry.level.rawValue)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(color(for: entry.level))
                            .frame(width: 56, alignment: .leading)
                        Text(entry.message)
                            .font(.system(size: 12, design: .monospaced))
                    }
                }
            }
            .navigationTitle("Журнал")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(onlyProblems ? "Все записи" : "Только проблемы") {
                        onlyProblems.toggle()
                    }
                }
            }
        }
        .onAppear { reload() }
        .onReceive(timer) { _ in reload() }
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .error: return Theme.iosRed
        case .warning: return Theme.iosOrange
        case .info: return Theme.tint
        case .debug: return Theme.labelSecondary
        }
    }

    private func reload() {
        entries = Array(AppLogger.shared.entries().suffix(400).reversed())
    }
}

/// Активные сессии.
struct SessionsScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.activeSessions.isEmpty {
                    Text("Активных сессий нет")
                        .foregroundStyle(Theme.labelSecondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(store.activeSessions, id: \.hash) { session in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.computerName ?? "Сервер")
                                .foregroundStyle(.white)
                            Text("Сессия активна")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.labelSecondary)
                        }
                        Spacer()
                        Button("Завершить") {
                            store.finishActiveSession(hash: session.hash)
                        }
                        .font(.system(size: 14, weight: .semibold))
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Активные сессии")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
            }
        }
        .task { await store.refreshActiveSessions() }
    }
}