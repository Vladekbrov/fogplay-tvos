import SwiftUI
import FogPlayCore

/// Точка входа нового приложения.
///
/// Корневой экран переключается по фазе: вход → каталог → подключение →
/// стрим. Фон приложения — общий плоский тёмный (`AppBackground`), поэтому
/// его не надо повторять на каждом экране.
@main
struct FogPlayTVApp: App {

    init() {
        // Краш-рейер ставится до первого экрана: иначе падение на старте
        // сессии остаётся без записи в журнале.
        CrashReporter.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Корневой экран: показывает экран по фазе сессии.
struct RootView: View {
    @StateObject private var store = SessionStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            AppBackground()

            Group {
                switch store.phase {
                case .login, .otp:
                    AuthScreen()
                case .catalog:
                    MainShell()
                case .connecting:
                    ConnectingScreen()
                case .streaming:
                    StreamScreen()
                }
            }
        }
        .environmentObject(store)
        .onChange(of: scenePhase) { phase in
            // Уход в фон = стрим не нужен: освобождаем сервер.
            if phase == .background { store.stopStream() }
        }
        // Кнопка «Назад»/Menu на пульте: во время стрима открывает меню
        // сессии, в остальных экранах работает системный возврат.
        .onExitCommand {
            if store.phase == .streaming { store.toggleStreamMenu() }
        }
    }
}