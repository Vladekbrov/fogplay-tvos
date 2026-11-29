=== FILE: FogPlayTV/Views/AuthScreen.swift ===
import SwiftUI

/// Authentication screen for phone login and SMS verification.
/// Two stages: phone input (.login) and OTP code input (.otp).
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var phoneNumber = ""
    @State private var otpCode = ""
    @State private var errorMessage: String?
    @State private var showError = false
    
    var body: some View {
        VStack(spacing: 32) {
            // Logo / App name
            VStack(spacing: 8) {
                Text("FogPlay")
                    .font(.largeTitle)
                    .foregroundColor(Theme.mtsRed)
                
                Text("MTS Cloud Gaming")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
            }
            
            // Form content based on phase
            Group {
                if controller.phase == .login {
                    phoneInputSection
                } else if controller.phase == .otp(let phone) {
                    otpInputSection(phone: phone)
                }
            }
            
            // Error message
            if showError, let error = errorMessage {
                ErrorStateView(message: error) {
                    showError = false
                    errorMessage = nil
                }
            }
        }
        .padding(.horizontal, Theme.safeArea)
        .padding(.vertical, 40)
        .background {
            AppBackground()
        }
        .onAppear {
            // Auto-focus on phone field when appearing
            DispatchQueue.main.async {
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
            }
        }
        .onChange(of: controller.errorText) { newError in
            if let error = newError {
                errorMessage = error
                showError = true
            }
        }
    }
    
    // MARK: - Phone Input Section
    
    private var phoneInputSection: some View {
        VStack(spacing: 16) {
            Text("Введите номер телефона")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            TextField("79XXXXXXXXX", text: $phoneNumber)
                .keyboardType(.phonePad)
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(Theme.padding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Color.white.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
                .textContentType(.telephoneNumber)
                .focused(true)
            
            AppButton(title: "Отправить код") {
                submitPhone()
            }
            .disabled(phoneNumber.isEmpty || controller.isBusy)
        }
    }
    
    // MARK: - OTP Input Section
    
    private var otpInputSection: some View {
        let phone = extractPhoneFromOTPPhase()
        
        return VStack(spacing: 16) {
            Text("Введите код из SMS")
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
            
            Text("Код отправлен на \(phone)")
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
            
            SecureField("••••••", text: $otpCode)
                .font(.title2)
                .foregroundColor(Theme.textPrimary)
                .padding(Theme.padding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .fill(Color.white.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
                .textContentType(.oneTimeCode)
                .focused(true)
            
            HStack(spacing: 16) {
                AppButton(title: "Назад") {
                    controller.backToPhone()
                }
                
                AppButton(title: "Подтвердить") {
                    submitOTP()
                }
                .disabled(otpCode.isEmpty || controller.isBusy)
            }
        }
    }
    
    // MARK: - Actions
    
    private func submitPhone() {
        controller.submitPhone(phoneNumber)
    }
    
    private func submitOTP() {
        controller.submitOTP(otpCode)
    }
    
    private func extractPhoneFromOTPPhase() -> String {
        // Extract phone from OTP phase - we need to handle this differently
        // Since we don't have direct access, we'll use a different approach
        return phoneNumber // Fallback to stored value
    }
}

// MARK: - Preview
struct AuthScreen_Previews: PreviewProvider {
    static var previews: some View {
        AuthScreen()
            .environmentObject(SessionController())
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ComputersScreen.swift ===
import SwiftUI

/// Active sessions screen showing running game sessions.
/// Allows freeing up sessions by finishing them.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    @State private var isRefreshing = false
    @State private var selectedSession: FogplaySession?
    @State private var showConfirmAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Компьютеры")
                    .font(.largeTitle)
                    .foregroundColor(Theme.textPrimary)
                
                Spacer()
                
                Button(action: refresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                }
                .disabled(isRefreshing)
                .accessibilityLabel("Обновить сессии")
            }
            .padding(Theme.padding)
            
            // Sessions list
            if controller.activeSessions.isEmpty {
                EmptyStateView(
                    message: "Нет активных сессий",
                    systemImage: "play.fill"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(controller.activeSessions) { session in
                            ActiveSessionRow(
                                session: session,
                                game: getGameForSession(session)
                            ) {
                                selectedSession = session
                                showConfirmAlert = true
                            }
                        }
                    }
                    .padding(.horizontal, Theme.padding)
                    .padding(.vertical, Theme.padding)
                }
            }
        }
        .background {
            AppBackground()
        }
        .onAppear {
            controller.refreshActiveSessions()
        }
        .alert("Освободить сессию?", isPresented: $showConfirmAlert) {
            Button("Отмена", role: .cancel) { }
            Button("Освободить", role: .destructive) {
                if let session = selectedSession {
                    controller.finishActiveSession(hash: session.hash)
                }
            }
        } message: {
            Text("Сессия будет завершена и сервер освобожден")
        }
    }
    
    private func refresh() {
        isRefreshing = true
        controller.refreshActiveSessions()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isRefreshing = false
        }
    }
    
    private func getGameForSession(_ session: FogplaySession) -> FogplayGame {
        // Return a placeholder game - in real implementation this would
        // need to map sessions to games
        return FogplayGame(
            id: 0,
            name: "Игра",
            minPrice: nil,
            description: nil,
            images: [],
            metacriticScore: nil,
            gamepad: nil,
            savesOnline: nil
        )
    }
}

// MARK: - Active Session Row
struct ActiveSessionRow: View {
    let session: FogplaySession
    let game: FogplayGame
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(game.name)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text("Сессия: \(session.hash)")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.red)
                    .accessibilityLabel("Освободить")
            }
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .buttonStyle(ActiveSessionStyle())
    }
}

struct ActiveSessionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ProfileScreen.swift ===
import SwiftUI

/// User profile screen with account info, journal access, and logout.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var showJournal = false
    @State private var showLogoutAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                Text("Профиль")
                    .font(.largeTitle)
                    .foregroundColor(Theme.textPrimary)
            }
            .padding(.vertical, 40)
            
            // Account info
            VStack(alignment: .leading, spacing: 16) {
                InfoRow(label: "Телефон", value: controller.phoneNumber)
                
                InfoRow(label: "Версия", value: controller.appVersion)
                
                InfoRow(label: "Сборка", value: controller.appBuild)
                
                // Journal URL if present
                if let logURL = controller.logURL {
                    InfoRow(label: "Журнал", value: logURL)
                }
            }
            .padding(.horizontal, Theme.padding)
            .padding(.vertical, Theme.padding)
            
            Spacer()
            
            // Actions
            VStack(spacing: 12) {
                Button("Журнал") {
                    showJournal = true
                }
                .buttonStyle(ProfileButtonStyle())
                
                Button("Выйти из аккаунта") {
                    showLogoutAlert = true
                }
                .buttonStyle(LogoutButtonStyle())
            }
            .padding(.horizontal, Theme.padding)
            .padding(.bottom, Theme.padding)
        }
        .background {
            AppBackground()
        }
        .sheet(isPresented: $showJournal) {
            JournalScreen()
                .environmentObject(controller)
        }
        .alert("Выйти из аккаунта?", isPresented: $showLogoutAlert) {
            Button("Отмена", role: .cancel) { }
            Button("Выйти", role: .destructive) {
                controller.logout()
            }
        } message: {
            Text("Вы уверены, что хотите выйти из аккаунта?")
        }
    }
}

// MARK: - Supporting Views

struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label + ":")
                .font(.title3)
                .foregroundColor(Theme.textSecondary)
            
            Spacer()
            
            Text(value)
                .font(.title3)
                .foregroundColor(Theme.textPrimary)
        }
        .padding(.vertical, 8)
    }
}

struct ProfileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

struct LogoutButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.red.opacity(0.2))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.red, lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}
=== END ===

=== FILE: FogPlayTV/Views/JournalScreen.swift ===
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
=== END ===

=== FILE: FogPlayTV/Views/StreamScreen.swift ===
import SwiftUI

/// Fullscreen streaming screen with video surface and metrics overlay.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var showMenu = false
    @State private var selectedMenuItem = 0
    
    private let menuItems = [
        MenuItem(title: "Метрики", icon: "chart.bar", action: toggleMetrics),
        MenuItem(title: "Заполнение экрана", icon: "rectangle.portrait", action: toggleVideoFill),
        MenuItem(title: "Выйти", icon: "xmark.circle.fill", action: exitStream, isDestructive: true)
    ]
    
    var body: some View {
        ZStack {
            // Video surface fills the entire screen
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()
            
            // Metrics overlay (only when enabled)
            if controller.metricsEnabled {
                MetricsOverlay(metrics: controller.streamMetrics)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, Theme.safeArea)
                    .padding(.horizontal, Theme.safeArea)
            }
            
            // Stream menu
            if controller.streamMenuOpen {
                StreamMenu(items: menuItems, selectedIndex: $selectedMenuItem)
                    .onAppear {
                        // Focus first item when menu opens
                        selectedMenuItem = 0
                    }
            }
        }
        .background {
            Color.clear
        }
        .onReceive(controller.$streamMenuOpen) { isOpen in
            if isOpen {
                DispatchQueue.main.async {
                    selectedMenuItem = 0
                }
            }
        }
    }
    
    private func toggleMetrics() {
        controller.toggleMetrics()
        controller.closeStreamMenu()
    }
    
    private func toggleVideoFill() {
        controller.toggleVideoFill()
        controller.closeStreamMenu()
    }
    
    private func exitStream() {
        controller.closeStreamMenu()
        controller.stopStream()
    }
}

// MARK: - Supporting Views

struct MenuItem {
    let title: String
    let icon: String
    let action: () -> Void
    let isDestructive: Bool
}

struct StreamMenu: View {
    let items: [MenuItem]
    @Binding var selectedIndex: Int
    
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            VStack(spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    MenuItemRow(
                        item: item,
                        isSelected: selectedIndex == index,
                        isFocused: selectedIndex == index
                    )
                    .onTapGesture {
                        item.action()
                    }
                    .focused($selectedIndex == index)
                }
            }
            .padding(.horizontal, Theme.safeArea)
            .padding(.bottom, Theme.safeArea)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }
}

struct MenuItemRow: View {
    let item: MenuItem
    let isSelected: Bool
    let isFocused: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: item.icon)
                .font(.title2)
                .foregroundColor(item.isDestructive ? .red : Theme.textPrimary)
            
            Text(item.title)
                .font(.title3)
                .foregroundColor(item.isDestructive ? .red : Theme.textPrimary)
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.black.opacity(0.3))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .stroke(item.isDestructive ? Color.red : Color.clear, lineWidth: 2)
        )
        .scaleEffect(isFocused ? 1.05 : 1.0)
        .shadow(
            color: isFocused ? Theme.focusHighlight : .clear,
            radius: isFocused ? Theme.focusShadowRadius : 0,
            x: 0,
            y: 0
        )
    }
}

struct MetricsOverlay: View {
    let metrics: StreamMetrics
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 30) {
                MetricItem(title: "Ping", value: "\(metrics.ping) мс")
                MetricItem(title: "FPS", value: "\(metrics.fps)")
                MetricItem(title: "Потери", value: "\(metrics.frameDrops)%")
            }
            
            Text("Разрешение: \(metrics.resolution.0)×\(metrics.resolution.1)")
                .font(.caption)
                .monospacedDigit()
                .foregroundColor(Theme.textPrimary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(Color.clear)
    }
}

struct MetricItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)
            
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .foregroundColor(Theme.textPrimary)
        }
    }
}
=== END ===

=== FILE: FogPlayTV/Views/ConnectingScreen.swift ===
import SwiftUI

/// Screen shown while establishing a stream connection.
/// Displays status text and allows cancellation.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController
    
    var body: some View {
        VStack(spacing: 32) {
            // Logo / App name
            VStack(spacing: 8) {
                Text("FogPlay")
                    .font(.largeTitle)
                    .foregroundColor(Theme.mtsRed)
                
                Text("Подключение...")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
            }
            
            // Status and progress
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: Theme.mtsRed))
                    .scaleEffect(2.0)
                
                if controller.statusText.isEmpty {
                    Text("Ожидание соединения...")
                        .font(.title3)
                        .foregroundColor(Theme.textSecondary)
                } else {
                    Text(controller.statusText)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                }
            }
            
            // Cancel button
            Button("Отменить") {
                controller.stopStream()
            }
            .buttonStyle(CancelButtonStyle())
        }
        .padding(.horizontal, Theme.safeArea)
        .padding(.vertical, 40)
        .background {
            AppBackground()
        }
    }
}

struct CancelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.red.opacity(0.2))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .stroke(Color.red, lineWidth: 1)
            )
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}
=== END ===