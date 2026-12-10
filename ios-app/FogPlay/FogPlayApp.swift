import SwiftUI
import FogPlayCore

/// Точка входа iOS-приложения FogPlay.
///
/// Оболочка — по концепту GigaStudio: четыре вкладки (Главная / Каталог /
/// Библиотека / Профиль), плавающая панель вкладок и полноэкранный экран
/// игры поверх контента. На iOS 26 системная панель вкладок сама получает
/// Liquid Glass — свои эффекты на ней не добавляем.
@main
struct FogPlayApp: App {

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

/// Корневой экран: авторизация → оболочка с вкладками; поверх —
/// подключение и стрим.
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
    }
}

/// Оболочка с вкладками концепта.
struct MainShell: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        TabView {
            HomeScreen()
                .tabItem {
                    Image(systemName: "house")
                    Text("Главная")
                }
                .tag(MainTab.home)

            CatalogScreen()
                .tabItem {
                    Image(systemName: "square.grid.2x2")
                    Text("Каталог")
                }
                .tag(MainTab.catalog)

            LibraryScreen()
                .tabItem {
                    Image(systemName: "books.vertical")
                    Text("Библиотека")
                }
                .tag(MainTab.library)

            ProfileScreen()
                .tabItem {
                    Image(systemName: "person.crop.circle")
                    Text("Профиль")
                }
                .tag(MainTab.profile)
        }
        .tint(Theme.tint)
        .environmentObject(store)
    }
}

enum MainTab: String, CaseIterable, Identifiable {
    case home, catalog, library, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .catalog: return "Каталог"
        case .library: return "Библиотека"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .catalog: return "square.grid.2x2"
        case .library: return "books.vertical"
        case .profile: return "person.crop.circle"
        }
    }
}