```swift
// FogPlayTV/Views/AuthScreen.swift

import SwiftUI

/// The authentication screen, handling phone number entry and OTP verification.
struct AuthScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var phoneNumber = ""
    @State private var otpCode = ""
    @FocusState private var isPhoneNumberFocused: Bool
    @FocusState private var isOtpCodeFocused: Bool

    var body: some View {
        VStack(spacing: Theme.spacing) {
            Text("Вход")
                .font(Theme.largeTitle)
                .foregroundColor(.white)
                .padding(.bottom, Theme.spacing)

            if controller.phase == .login {
                TextField("Номер телефона", text: $phoneNumber)
                    .keyboardType(.phonePad)
                    .focused($isPhoneNumberFocused)
                    .onSubmit {
                        controller.submitPhone(phoneNumber)
                    }
            } else if controller.phase == .otp {
                TextField("Код из SMS", text: $otpCode)
                    .keyboardType(.numberPad)
                    .focused($isOtpCodeFocused)
                    .onSubmit {
                        controller.submitOTP(otpCode)
                    }
                Button("Назад к номеру телефона") {
                    controller.backToPhone()
                }
                .buttonStyle(.bordered)
            }

            if let error = controller.errorText {
                Text(error)
                    .font(Theme.caption)
                    .foregroundColor(Theme.errorText)
            }

            Button(controller.phase == .login ? "Получить код" : "Войти") {
                if controller.phase == .login {
                    controller.submitPhone(phoneNumber)
                } else {
                    controller.submitOTP(otpCode)
                }
            }
            .buttonStyle(.prominent)
            .disabled(controller.isBusy)
        }
        .padding(Theme.safeAreaMargin)
        .background { AppBackground() }
        .onAppear {
            if controller.phase == .login {
                isPhoneNumberFocused = true
            } else {
                isOtpCodeFocused = true
            }
        }
    }
}
```

```swift
// FogPlayTV/Views/ComputersScreen.swift

import SwiftUI

/// The computers screen, displaying active sessions and allowing for their termination.
struct ComputersScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        NavigationStack {
            ScrollView {
                if controller.activeSessions.isEmpty {
                    ScreenState(state: .empty(message: "Нет активных сессий"), retryAction: nil)
                } else {
                    VStack(alignment: .leading, spacing: Theme.spacing) {
                        Text("Активные сессии")
                            .font(Theme.body)
                            .foregroundColor(.white)
                        ForEach(controller.activeSessions, id: \.hash) { session in
                            HStack {
                                Text(session.computerName ?? "Неизвестно")
                                    .font(Theme.caption)
                                    .foregroundColor(Theme.secondaryText)
                                Spacer()
                                Button("Освободить") {
                                    controller.finishActiveSession(hash: session.hash)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(Theme.safeAreaMargin)
                }
            }
            .navigationTitle("Компьютеры")
            .toolbar {
                Button(action: {
                    controller.refreshActiveSessions()
                }) {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
    }
}
```

```swift
// FogPlayTV/Views/ProfileScreen.swift

import SwiftUI

/// The profile screen, displaying user information and providing access to the journal.
struct ProfileScreen: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Text("Профиль")
                    .font(Theme.largeTitle)
                    .foregroundColor(.white)
                Text("Номер телефона: \(controller.phoneNumber)")
                    .font(Theme.body)
                    .foregroundColor(Theme.secondaryText)
                Text("Версия: \(controller.appVersion) (build \(controller.appBuild))")
                    .font(Theme.caption)
                    .foregroundColor(Theme.secondaryText)
                if let logURL = controller.logURL {
                    Text("URL журнала: \(logURL)")
                        .font(Theme.caption)
                        .foregroundColor(Theme.secondaryText)
                }
                Button("Журнал") {
                    showJournal = true
                }
                .buttonStyle(.bordered)
                Button("Выйти из аккаунта", role: .destructive) {
                    controller.logout()
                }
                .buttonStyle(.bordered)
            }
            .padding(Theme.safeAreaMargin)
            .sheet(isPresented: $showJournal) {
                JournalScreen()
            }
        }
    }
}
```

```swift
// FogPlayTV/Views/JournalScreen.swift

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
```

```swift
// FogPlayTV/Views/StreamScreen.swift

import SwiftUI

/// The streaming screen, displaying the video feed and providing control options.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .edgesIgnoringSafeArea(.all)

            if controller.metricsEnabled {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Ping: \(controller.streamMetrics.ping) ms")
                    Text("FPS: \(controller.streamMetrics.fps)")
                    Text("Frame Drops: \(controller.streamMetrics.frameDrops)")
                    Text("Resolution: \(controller.streamMetrics.resolution)")
                }
                .font(Theme.caption.monospaced())
                .foregroundColor(.white)
                .padding()
                .background(Color.black.opacity(0.5))
                .cornerRadius(10)
                .position(x: 100, y: 100)
            }

            if controller.streamMenuOpen {
                VStack(spacing: Theme.spacing) {
                    Button("Метрики") {
                        controller.toggleMetrics()
                    }
                    Button("Полноэкранный режим") {
                        controller.toggleVideoFill()
                    }
                    Button("Выход", role: .destructive) {
                        controller.closeStreamMenu()
                        controller.stopStream()
                    }
                }
                .font(Theme.body)
                .padding()
                .background(
                    #available(tvOS 26, *) ?
                    Material.ultraThinMaterial.opacity(0.65) :
                    Color.black.opacity(0.5)
                )
                .cornerRadius(15)
                .position(x: 100, y: 200)
            }
        }
        .onAppear {
            controller.streamMenuOpen = false
        }
    }
}
```

```swift
// FogPlayTV/Views/ConnectingScreen.swift

import SwiftUI

/// The connecting screen, displayed while waiting for a stream to start.
struct ConnectingScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        VStack(spacing: Theme.spacing) {
            ProgressView()
                .scaleEffect(1.5)
            Text(controller.statusText)
                .font(Theme.body)
                .foregroundColor(.white)
            Button("Отмена") {
                controller.stopStream()
            }
            .buttonStyle(.bordered)
        }
        .padding(Theme.safeAreaMargin)
        .background { AppBackground() }
    }
}
```