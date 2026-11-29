import SwiftUI
import FogPlayCore

@main
struct FogPlayTVApp: App {

    init() {
        // Перехват фатальных сбоев ставим раньше всех остальных подсистем:
        // до журнала, до лог-сервера и до сети. Иначе сбой, случившийся на
        // старте, снова останется без записи (журнал живёт только в памяти).
        CrashReporter.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Корневой экран: выбор экрана по фазе сессии.
struct RootView: View {
    @StateObject private var controller: SessionController
    // Приложение уходит в фон (на tvOS — нажатие Menu/Home): система
    // отменит сетевые задачи, трансляция умрёт в любом случае. Завершаем
    // сессию сами и чисто, чтобы возврат был в меню, а не мёртвый стрим
    // с ошибкой «Operation canceled» на экране.
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let factory: () -> RTCClient = {
            #if canImport(WebRTC)
            return WebRTCClient()
            #else
            return StubRTCClient()
            #endif
        }
        _controller = StateObject(wrappedValue: SessionController(rtcFactory: factory))
    }

    var body: some View {
        Group {
            switch controller.phase {
            case .login, .otp:
                LoginView()
            case .catalog:
                MainMenuView()
            case .connecting, .streaming:
                StreamView()
            }
        }
        .environmentObject(controller)
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                controller.stopStream()
            }
        }
        // Кнопка «Назад»/B на пульте: во время стрима открывает и закрывает
        // меню сессии и НЕ уводит приложение на главный экран.
        .onExitCommand {
            controller.toggleStreamMenu()
        }
    }
}