import SwiftUI
import FogPlayCore

/// «Профиль» — по образцу `ProfileFragment` (`phone_profile_fragment.xml`)
/// обычной версии: аватар и номер телефона, кнопки поддержки и выхода,
/// далее ячейки меню (MTSCell): «Активные сессии», «Способы оплаты»,
/// «Геймпад».
struct ProfileScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var showJournal = false
    @State private var showSessions = false
    @State private var note: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                TitleBar(title: "Профиль")

                // Шапка: аватар, номер, поддержка, выход
                HStack(spacing: 20) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Theme.textSecondary)
                        .focusable(true)

                    Text(store.phoneNumber.isEmpty ? "номер не сохранён" : "+\(store.phoneNumber)")
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                        .focusable(true)

                    Spacer(minLength: 24)

                    Button {
                        showJournal = true
                    } label: {
                        Image(systemName: "wrench.and.screwdriver")
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.link)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Журнал")

                    Button {
                        store.logout()
                    } label: {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.destructive)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Выход из аккаунта")
                }

                // Ячейки меню — как MTSCell в обычной версии
                VStack(alignment: .leading, spacing: 12) {
                    ProfileCell(
                        symbol: "clock.arrow.circlepath",
                        title: "Активные сессии",
                        subtitle: "Продолжи начатую игру"
                    ) {
                        showSessions = true
                    }

                    ProfileCell(
                        symbol: "creditcard",
                        title: "Способы оплаты",
                        subtitle: "Сменить карту для оплаты"
                    ) {
                        note = "Способы оплаты и привязка карты — на fogplay.mts.ru в разделе «Профиль»"
                    }

                    ProfileCell(
                        symbol: "gamecontroller",
                        title: "Геймпад",
                        subtitle: "Настройка кнопок и осей"
                    ) {
                        note = "Геймпад и Siri Remote настраиваются автоматически"
                    }

                    ProfileCell(
                        symbol: "info.circle",
                        title: "О приложении",
                        subtitle: "Версия \(Bundle.appVersion)"
                    ) {}
                }

                if let url = store.logURL {
                    Text("Журнал диагностики: \(url)")
                        .font(Theme.badge)
                        .foregroundStyle(Theme.textSecondary)
                        .focusable(true)
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
        .task { await store.refreshActiveSessions() }
    }
}

/// Журнал работы — читается прямо на телевизоре.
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

/// Активные сессии — «Продолжить начатую игру» из профиля.
struct SessionsScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if store.activeSessions.isEmpty {
                        ScreenState(kind: .empty("Активных сессий нет")) {
                            Task { await store.refreshActiveSessions() }
                        }
                    } else {
                        ForEach(store.activeSessions, id: \.hash) { session in
                            HStack(spacing: 20) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Сессия")
                                        .font(Theme.cardTitle)
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(session.computerName ?? "")
                                        .font(Theme.badge)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Spacer(minLength: 16)
                                ConnectButton(title: "Завершить") {
                                    store.finishActiveSession(hash: session.hash)
                                }
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.cardServer,
                                        in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, Theme.safeInset)
                .padding(.vertical, 32)
            }
            .navigationTitle("Активные сессии")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
            }
        }
        .task { await store.refreshActiveSessions() }
    }
}