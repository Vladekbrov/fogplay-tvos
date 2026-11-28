import Foundation
import FogPlayCore

extension SessionController {
    /// Единственный экземпляр на приложение: нужен и SwiftUI-экранам
    /// (логин, стрим), и UIKit-вкладкам (`UIHostingController`), которые
    /// создаются вне SwiftUI-иерархии.
    static let shared: SessionController = {
        let factory: () -> RTCClient = {
            #if canImport(WebRTC)
            return WebRTCClient()
            #else
            return StubRTCClient()
            #endif
        }
        return SessionController(rtcFactory: factory)
    }()
}