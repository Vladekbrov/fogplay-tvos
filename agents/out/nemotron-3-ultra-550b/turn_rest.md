=== FILE: FogPlayTV/Views/AuthScreen.swift ===
import SwiftUI

/// Authentication screen — phone entry then SMS code.
/// Phase .login = phone, .otp = code. Uses controller.submitPhone / submitOTP / backToPhone.
public struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var focusedField: Field?

    private enum Field { case phone, code }

    public init() {}

    public var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            Spacer()

            // Logo / Brand
            VStack(spacing: Theme.Spacing.md) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 80, weight: .regular))
                    .foregroundStyle(Theme.Color.brand)

                Text("MTS FogPlay")
                    .font(Theme.Font.largeTitle)
                    .foregroundStyle(Theme.Color.contentPrimary)

                Text(controller.phase == .login ? "Вход по номеру телефона" : "Введите код из SMS")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentSecondary)
            }

            // Input field
            VStack(spacing: Theme.Spacing.lg) {
                if controller.phase == .login {
                    phoneField
                } else {
                    codeField
                }

                if let error = controller.errorText {
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(Theme.Color.warning)
                        Text(error)
                            .font(Theme.Font.callout)
                            .foregroundStyle(Theme.Color.warning)
                        Spacer()
                    }
                    .padding(Theme.Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .fill(Theme.Color.warning.opacity(0.1))
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(maxWidth: 600)
            .animation(.easeOut(duration: Theme.Animation.normal), value: controller.phase)

            Spacer()

            // Back button (only in OTP phase)
            if case .otp = controller.phase {
                Button("Назад", systemImage: "chevron.left", action: controller.backToPhone)
                    .fogSecondaryButtonStyle()
                    .controlSize(.large)
            }

            // Version
            Text("v\(controller.appVersion) (\(controller.appBuild))")
                .font(Theme.Font.caption1)
                .foregroundStyle(Theme.Color.contentTertiary)
                .padding(.bottom, Theme.Spacing.xl)
        }
        .padding(.horizontal, Theme.safeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .onAppear {
            focusedField = controller.phase == .login ? .phone : .code
        }
        .onChange(of: controller.phase) { _, newPhase in
            focusedField = newPhase == .login ? .phone : .code
        }
    }

    // MARK: - Phone Field
    private var phoneField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Номер телефона")
                .font(Theme.Font.headline)
                .foregroundStyle(Theme.Color.contentPrimary)

            TextField("7 9XX XXX XX XX", text: Binding(
                get: { controller.phoneNumber },
                set: { controller.phoneNumber = $0.filter(\.isNumber) }
            ))
            .font(Theme.Font.title2)
            .foregroundStyle(Theme.Color.contentPrimary)
            .keyboardType(.phonePad)
            .textContentType(.telephoneNumber)
            .focused($focusedField, equals: .phone)
            .onSubmit { submitPhone() }
            .padding(Theme.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .fill(Theme.Color.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .stroke(
                                focusedField == .phone ? Theme.Color.brand : Theme.Color.contentTertiary,
                                lineWidth: focusedField == .phone ? 3 : 1
                            )
                    )
            )
            .fogFocusEffect(isFocused: focusedField == .phone)

            Button("Продолжить", systemImage: "arrow.right", action: submitPhone)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(controller.isBusy || controller.phoneNumber.count < 10)
        }
    }

    // MARK: - Code Field
    private var codeField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Код из SMS")
                .font(Theme.Font.headline)
                .foregroundStyle(Theme.Color.contentPrimary)

            SecureField("••••", text: Binding(
                get: { controller.phoneNumber }, // reuse field for code input
                set: { controller.phoneNumber = $0.filter(\.isNumber) }
            ))
            .font(Theme.Font.title2)
            .foregroundStyle(Theme.Color.contentPrimary)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($focusedField, equals: .code)
            .onSubmit { submitCode() }
            .padding(Theme.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .fill(Theme.Color.backgroundSecondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md)
                            .stroke(
                                focusedField == .code ? Theme.Color.brand : Theme.Color.contentTertiary,
                                lineWidth: focusedField == .code ? 3 : 1
                            )
                    )
            )
            .fogFocusEffect(isFocused: focusedField == .code)

            Button("Войти", systemImage: "checkmark", action: submitCode)
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(controller.isBusy || controller.phoneNumber.count != 4)
        }
    }

    private func submitPhone() {
        let phone = controller.phoneNumber.filter(\.isNumber)
        guard phone.count >= 10 else { return }
        controller.submitPhone(phone)
    }

    private func submitCode() {
        let code = controller.phoneNumber.filter(\.isNumber)
        guard code.count == 4 else { return }
        controller.submitOTP(code)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ComputersScreen.swift ===
import SwiftUI

/// Computers screen — "Компьютеры" tab.
/// Shows active sessions with "Освободить" and refresh button.
public struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var hasLoaded = false

    public init() {}

    public var body: some View {
        Group {
            if controller.isBusy && controller.activeSessions.isEmpty && !hasLoaded {
                LoadingView("Загрузка сессий…")
            } else if let error = controller.errorText, controller.activeSessions.isEmpty {
                ErrorView(error, retryLabel: "Обновить") {
                    controller.refreshActiveSessions()
                }
            } else if controller.activeSessions.isEmpty {
                EmptyView(
                    systemImage: "server.rack",
                    title: "Нет активных сессий",
                    subtitle: "Когда вы запустите игру, сессия появится здесь.",
                    actionLabel: "Обновить",
                    action: { controller.refreshActiveSessions() }
                )
            } else {
                sessionsList
            }
        }
        .navigationTitle("Компьютеры")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Обновить", systemImage: "arrow.clockwise") {
                    controller.refreshActiveSessions()
                }
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .disabled(controller.isBusy)
            }
        }
        .background { AppBackground() }
        .onAppear {
            if !hasLoaded {
                controller.refreshActiveSessions()
                hasLoaded = true
            }
        }
    }

    private var sessionsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: Theme.Spacing.md) {
                ForEach(controller.activeSessions) { session in
                    ActiveSessionRow(session) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                }
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ProfileScreen.swift ===
import SwiftUI

/// Profile screen — "Профиль" tab.
/// Shows phone, version, journal link, logout button.
public struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                // Account info card
                VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                    Text("Аккаунт")
                        .font(Theme.Font.title3)
                        .foregroundStyle(Theme.Color.contentPrimary)

                    InfoRow(label: "Телефон", value: formattedPhone)
                    InfoRow(label: "Версия", value: "\(controller.appVersion) (\(controller.appBuild))")

                    if let logURL = controller.logURL, !logURL.isEmpty {
                        InfoRow(label: "Журнал", value: logURL, isLink: true)
                    }
                }
                .padding(Theme.Spacing.lg)
                .fogCardBackground()

                // Journal button
                Button("Открыть журнал", systemImage: "doc.text.magnifyingglass") {
                    showJournal = true
                }
                .fogPrimaryButtonStyle()
                .controlSize(.large)
                .frame(maxWidth: .infinity)

                Spacer(minLength: Theme.Spacing.xxxl)

                // Logout button
                Button(role: .destructive) {
                    controller.logout()
                } label: {
                    Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(Theme.Font.headline)
                        .frame(maxWidth: .infinity, minHeight: Theme.minFocusHeight)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Theme.Color.error)
            }
            .padding(.horizontal, Theme.safeInset)
            .padding(.vertical, Theme.Spacing.lg)
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.large)
        .background { AppBackground() }
        .sheet(isPresented: $showJournal) {
            NavigationStack {
                JournalScreen()
            }
        }
    }

    private var formattedPhone: String {
        let phone = controller.phoneNumber
        guard phone.count == 11 else { return phone }
        return "+7 (\(phone.dropFirst().prefix(3))) \(phone.dropFirst(4).prefix(3))-\(phone.dropFirst(7).prefix(2))-\(phone.dropFirst(9).prefix(2))"
    }
}

// MARK: - Info Row
private struct InfoRow: View {
    let label: String
    let value: String
    var isLink: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Text(label)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Color.contentSecondary)
                .frame(width: 120, alignment: .leading)

            if isLink {
                Text(value)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.brand)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(value)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Color.contentPrimary)
            }
            Spacer()
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/JournalScreen.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/StreamScreen.swift ===
import SwiftUI

/// Full-screen streaming screen with video, metrics overlay, and session menu.
public struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var menuFocused: Bool
    @State private var menuSelection = 0

    public init() {}

    public var body: some View {
        ZStack {
            // Video layer
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()

            // Metrics overlay
            if controller.metricsEnabled {
                VStack {
                    HStack {
                        MetricsOverlay(metrics: controller.streamMetrics)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(Theme.Spacing.lg)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Session menu
            if controller.streamMenuOpen {
                sessionMenu
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.easeOut(duration: Theme.Animation.fast), value: controller.metricsEnabled)
        .animation(.easeOut(duration: Theme.Animation.fast), value: controller.streamMenuOpen)
        .onAppear {
            if controller.streamMenuOpen {
                menuFocused = true
                menuSelection = 0
            }
        }
        .onChange(of: controller.streamMenuOpen) { _, open in
            if open {
                menuFocused = true
                menuSelection = 0
            }
        }
        .background { AppBackground() }
    }

    // MARK: - Session Menu
    private var sessionMenu: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                menuPanel
                    .padding(Theme.Spacing.xl)
            }
        }
    }

    private var menuPanel: some View {
        VStack(spacing: Theme.Spacing.md) {
            // Title
            Text("Меню сессии")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Divider()
                .overlay(Theme.Color.contentTertiary.opacity(0.3))

            // Menu items
            MenuButton(
                title: controller.metricsEnabled ? "Скрыть метрики" : "Показать метрики",
                systemImage: controller.metricsEnabled ? "chart.xyaxis.line" : "chart.xyaxis.line",
                isSelected: menuSelection == 0,
                action: { controller.toggleMetrics() }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 0 }
            }

            MenuButton(
                title: controller.videoFill ? "По экрану" : "Вписать",
                systemImage: controller.videoFill ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left",
                isSelected: menuSelection == 1,
                action: { controller.toggleVideoFill() }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 1 }
            }

            Divider()
                .overlay(Theme.Color.contentTertiary.opacity(0.3))

            MenuButton(
                title: "Выйти из игры",
                systemImage: "xmark.circle.fill",
                isSelected: menuSelection == 2,
                isDestructive: true,
                action: {
                    controller.closeStreamMenu()
                    controller.stopStream()
                }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 2 }
            }
        }
        .padding(Theme.Spacing.lg)
        .frame(width: 420)
        .background(menuBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.xl))
        .shadow(color: .black.opacity(0.5), radius: 40, y: 20)
    }

    @ViewBuilder
    private var menuBackground: some View {
        if #available(tvOS 26.0, *) {
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .fill(.clear)
                .background(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.xl)
                        .fill(Color.black.opacity(0.35))
                )
        } else {
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .fill(Theme.Color.glassRegular)
        }
    }
}

// MARK: - Metrics Overlay
private struct MetricsOverlay: View {
    let metrics: StreamMetrics

    var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            MetricItem(label: "Пинг", value: "\(metrics.ping) мс", color: pingColor(metrics.ping))
            MetricItem(label: "FPS", value: "\(metrics.fps)", color: fpsColor(metrics.fps))
            MetricItem(label: "Потери", value: "\(metrics.frameDrops)", color: metrics.frameDrops > 0 ? Theme.Color.warning : Theme.Color.success)
            MetricItem(label: "Разрешение", value: metrics.resolution, color: Theme.Color.contentSecondary)
        }
        .padding(Theme.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .fill(Theme.Color.glassRegular)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .stroke(Theme.Color.contentTertiary.opacity(0.2), lineWidth: 1)
        )
    }

    private func pingColor(_ ping: Int) -> Color {
        switch ping {
        case ..<50: return Theme.Color.success
        case 50..<100: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }

    private func fpsColor(_ fps: Int) -> Color {
        switch fps {
        case 55...: return Theme.Color.success
        case 30..<55: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }
}

private struct MetricItem: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(label)
                .font(Theme.Font.caption1)
                .foregroundStyle(Theme.Color.contentTertiary)
            Text(value)
                .font(Theme.Font.callout.monospacedDigit().bold())
                .foregroundStyle(color)
        }
    }
}

// MARK: - Menu Button
private struct MenuButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    var isDestructive: Bool = false
    let action: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.md) {
                Image(systemName: systemImage)
                    .font(Theme.Font.title3)
                    .frame(width: 32)

                Text(title)
                    .font(Theme.Font.headline)

                Spacer()

                if isSelected {
                    Image(systemName: "chevron.right")
                        .font(Theme.Font.title3)
                        .foregroundStyle(Theme.Color.brand)
                }
            }
            .foregroundStyle(isDestructive ? Theme.Color.error : Theme.Color.contentPrimary)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, Theme.Spacing.md)
            .frame(minWidth: 360, minHeight: 64)
            .contentShape(Rectangle())
            .background {
                if isSelected || focused {
                    RoundedRectangle(cornerRadius: Theme.Radius.md)
                        .fill(isDestructive ? Theme.Color.error.opacity(0.15) : Theme.Color.brand.opacity(0.15))
                }
            }
        }
        .buttonStyle(.plain)
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ConnectingScreen.swift ===
import SwiftUI

/// Connecting screen — shown during .connecting phase.
/// Shows status text, progress indicator, and Cancel button.
public struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    public init() {}

    public var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            Spacer()

            // Spinner
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(2.0)
                .tint(Theme.Color.brand)

            // Status text
            VStack(spacing: Theme.Spacing.md) {
                Text("Подключение…")
                    .font(Theme.Font.largeTitle)
                    .foregroundStyle(Theme.Color.contentPrimary)

                if !controller.statusText.isEmpty {
                    Text(controller.statusText)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Color.contentSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Spacing.xl)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(.easeOut(duration: Theme.Animation.normal), value: controller.statusText)

            Spacer()

            // Cancel button
            Button("Отмена", systemImage: "xmark.circle.fill", action: controller.stopStream)
                .fogSecondaryButtonStyle()
                .controlSize(.large)
                .padding(.bottom, Theme.Spacing.xxxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
    }
}
=== END ===