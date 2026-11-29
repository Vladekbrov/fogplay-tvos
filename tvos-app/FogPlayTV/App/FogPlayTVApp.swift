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
    // Один контроллер на приложение: его же берут UIKit-вкладки меню.
    @StateObject private var controller = SessionController.shared
    // Приложение уходит в фон (на tvOS — нажатие Menu/Home): система
    // отменит сетевые задачи, трансляция умрёт в любом случае. Завершаем
    // сессию сами и чисто, чтобы возврат был в меню, а не мёртвый стрим
    // с ошибкой «Operation canceled» на экране.
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch controller.phase {
            case .login, .otp:
                LoginView()
            case .catalog:
                MainMenuView()
                    .environmentObject(controller)
            case .connecting:
                // Фаза подключения получила свой экран: раньше между выбором
                // сервера и видео пользователь видел старый каталог или чёрный
                // экран без объяснения.
                ConnectingOverlay()
                    .environmentObject(controller)
            case .streaming:
                StreamView()
                    .environmentObject(controller)
            }
        }
        .environmentObject(controller)
        .onAppear {
            // DEBUG: заглушка каталога для UI-тестов в симуляторе.
            #if DEBUG
            controller.installStubCatalogIfRequested()
            #endif
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                controller.stopStream()
            }
        }
        // Кнопка «Назад»/B на пульте: во время стрима открывает и закрывает
        // меню сессии и НЕ уводит приложение на главный экран.
        .onExitCommand {
            // Меню сессии открываем только во время стрима: в каталоге
            // кнопка Menu закрывает шторку экрана игры, и оба обработчика
            // не должны срабатывать одновременно.
            if controller.phase == .streaming || controller.phase == .connecting {
                controller.toggleStreamMenu()
            }
        }
    }
}