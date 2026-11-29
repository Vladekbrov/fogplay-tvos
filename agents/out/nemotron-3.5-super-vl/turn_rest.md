=== FILE: FogPlayTV/Views/AuthScreen.swift ===
import SwiftUI

/// Login screen: phone entry, then SMS code entry.
/// The stage is driven by controller.phase (.login vs .otp).
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var isInputFocused: Bool
    @State private var phoneInput = ""
    @State private var otpInput = ""

    var body: some View {
        Group {
            if controller.phase == .otp {
                otpStage
            } else {
                phoneStage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
        .onAppear { isInputFocused = true }
    }

    // MARK: - Phone stage

    private var phoneStage: some View {
        VStack(spacing: Theme.spacing) {
            Text("Вход в FogPlay")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.primaryText)

            TextField("Номер телефона", text: $phoneInput)
                .font(Theme.bodyFont)
                .focused($isInputFocused)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .padding(Theme.smallSpacing)
                .background(Theme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            if let error = controller.errorText, !error.isEmpty {
                authErrorView(message: error, retry: {
                    controller.submitPhone(phoneInput)
                })
            }

            PrimaryButton(action: {
                controller.submitPhone(phoneInput)
            }) {
                Text("Получить код")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            Spacer(minLength: 0)
        }
        .padding(Theme.screenPadding)
    }

    // MARK: - OTP stage

    private var otpStage: some View {
        VStack(spacing: Theme.spacing) {
            Text("Код подтверждения")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.primaryText)

            Text(controller.phoneNumber)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)

            SecureField("Код из SMS", text: $otpInput)
                .font(Theme.bodyFont)
                .focused($isInputFocused)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .padding(Theme.smallSpacing)
                .background(Theme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

            if let error = controller.errorText, !error.isEmpty {
                authErrorView(message: error, retry: {
                    controller.submitOTP(otpInput)
                })
            }

            HStack(spacing: Theme.smallSpacing) {
                SecondaryButton(action: {
                    controller.backToPhone()
                }) {
                    Label("Назад", systemImage: "chevron.left")
                }
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)

                PrimaryButton(action: {
                    controller.submitOTP(otpInput)
                }) {
                    Text("Войти")
                }
                .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
            }

            Spacer(minLength: 0)
        }
        .padding(Theme.screenPadding)
    }

    // MARK: - Error with retry

    @ViewBuilder
    private func authErrorView(message: String, retry: @escaping () -> Void) -> some View {
        VStack(spacing: Theme.smallSpacing) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(Theme.headingFont)
                .foregroundStyle(Theme.error)

            Text(message)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)

            PrimaryButton(action: retry) {
                Label("Попробовать ещё раз", systemImage: "arrow.clockwise")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ComputersScreen.swift ===
import SwiftUI

/// "Компьютеры" section: active sessions with release and refresh.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        NavigationStack {
            Group {
                if controller.isBusy && controller.activeSessions.isEmpty {
                    ScreenState(kind: .loading, retryAction: nil)
                } else if let error = controller.errorText, !error.isEmpty {
                    ScreenState(kind: .error(message: error), retryAction: {
                        controller.refreshActiveSessions()
                    })
                } else if controller.activeSessions.isEmpty {
                    ScreenState(
                        kind: .empty(
                            title: "Нет активных сессий",
                            message: "Вы не запускали игры на удалённых компьютерах."
                        ),
                        retryAction: {
                            controller.refreshActiveSessions()
                        }
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: Theme.smallSpacing) {
                            ForEach(controller.activeSessions) { session in
                                activeSessionRow(session)
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                }
            }
            .navigationTitle("Компьютеры")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        controller.refreshActiveSessions()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .focusableStyle()
                }
            }
            .background {
                AppBackground()
            }
            .onAppear {
                controller.refreshActiveSessions()
            }
        }
    }

    @ViewBuilder
    private func activeSessionRow(_ session: FogplaySession) -> some View {
        HStack {
            Text(session.computerName ?? "Компьютер")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)

            Spacer(minLength: 0)

            DestructiveButton(action: {
                controller.finishActiveSession(hash: session.hash)
            }) {
                Text("Освободить")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.spacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
        .focusableStyle()
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ProfileScreen.swift ===
import SwiftUI

/// "Профиль" section: account info, journal sheet, logout.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    Text("Профиль")
                        .font(Theme.titleFont)
                        .foregroundStyle(Theme.primaryText)

                    profileCard

                    journalSection

                    logoutButton

                    Spacer(minLength: 0)
                }
                .padding(Theme.screenPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Профиль")
            .background {
                AppBackground()
            }
            .sheet(isPresented: $showJournal) {
                JournalScreen()
            }
        }
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            Text("Номер телефона")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)

            Text(controller.phoneNumber.isEmpty ? "Не указан" : controller.phoneNumber)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)

            Divider()
                .background(Theme.secondaryText.opacity(0.3))

            Text("Версия приложения")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)

            Text("\(controller.appVersion) (\(controller.appBuild))")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
        }
        .padding(Theme.spacing)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }

    private var journalSection: some View {
        VStack(alignment: .leading, spacing: Theme.smallSpacing) {
            if let logURL = controller.logURL, !logURL.isEmpty {
                Text("Журнал событий")
                    .font(Theme.headingFont)
                    .foregroundStyle(Theme.primaryText)

                Text(logURL)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
            }

            SecondaryButton(action: {
                showJournal = true
            }) {
                Label("Журнал", systemImage: "doc.text")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
    }

    private var logoutButton: some View {
        DestructiveButton(action: {
            controller.logout()
        }) {
            Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
        }
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/JournalScreen.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/StreamScreen.swift ===
import SwiftUI

/// Fullscreen stream player with metrics overlay and session menu.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }

            if controller.metricsEnabled {
                metricsOverlay
            }

            if controller.streamMenuOpen {
                streamMenu
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
        .ignoresSafeArea()
    }

    // MARK: - Metrics overlay

    @ViewBuilder
    private var metricsOverlay: some View {
        VStack {
            HStack(spacing: Theme.smallSpacing) {
                metricCell("Пинг", value: "\(controller.streamMetrics.ping) мс")
                metricCell("FPS", value: "\(controller.streamMetrics.fps)")
                metricCell("Потери", value: "\(controller.streamMetrics.frameDrops)")
                metricCell("Разрешение", value: controller.streamMetrics.resolution)
            }
            .padding(Theme.smallSpacing)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    @ViewBuilder
    private func metricCell(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)
            Text(value)
                .font(.system(Theme.bodyFont, design: .monospaced))
                .foregroundStyle(Theme.primaryText)
        }
    }

    // MARK: - Session menu

    @ViewBuilder
    private var streamMenu: some View {
        VStack(spacing: Theme.smallSpacing) {
            menuButton(
                title: controller.metricsEnabled ? "Скрыть метрики" : "Показать метрики",
                icon: controller.metricsEnabled ? "chart.bar.fill" : "chart.bar",
                action: { controller.toggleMetrics() }
            )

            menuButton(
                title: controller.videoFill ? "Заполнить экран" : "Соотношение сторон",
                icon: controller.videoFill ? "expand" : "compress",
                action: { controller.toggleVideoFill() }
            )

            DestructiveButton(action: {
                controller.closeStreamMenu()
                controller.stopStream()
            }) {
                Label("Завершить сессию", systemImage: "power")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.spacing)
        .frame(maxWidth: Theme.minFocusWidth * 2.5)
        .background(menuBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }

    @ViewBuilder
    private func menuButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
        }
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        .focusableStyle()
    }

    private var menuBackground: some View {
        Group {
            if #available(tvOS 26, *) {
                Rectangle()
                    .fill(.glass)
                    .overlay(Color.black.opacity(0.35))
            } else {
                Rectangle()
                    .fill(.ultraThinMaterial)
            }
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ConnectingScreen.swift ===
import SwiftUI

/// Connecting screen shown while the app enters the .connecting phase.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        VStack(spacing: Theme.spacing) {
            ProgressView()

            Text(controller.statusText)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)

            PrimaryButton(action: {
                controller.stopStream()
            }) {
                Text("Отмена")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
    }
}
=== END ===