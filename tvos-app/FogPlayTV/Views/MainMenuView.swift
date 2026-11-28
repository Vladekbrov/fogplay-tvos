import SwiftUI
import FogPlayCore

/// Обёртка SwiftUI над нативным `UITabBarController` tvOS.
struct MainMenuView: UIViewControllerRepresentable {

    func makeUIViewController(context: Context) -> MainTabBarController {
        MainTabBarController()
    }

    func updateUIViewController(_ uiViewController: MainTabBarController, context: Context) {}
}