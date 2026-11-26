import SwiftUI
import FogPlayCore

@main
struct FogPlayTVApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Корневой экран: выбор экрана по фазе сессии.
struct RootView: View {
    @StateObject private var controller: SessionController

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
                CatalogView()
            case .connecting, .streaming:
                StreamView()
            }
        }
        .environmentObject(controller)
    }
}