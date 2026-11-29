import UIKit
import SwiftUI
import FogPlayCore

/// Главное меню приложения — нативный `UITabBarController`.
///
/// Почему UIKit: на tvOS панель пунктов **сверху**, системное размытие,
/// фокусное поведение и анимации берёт на себя система — это официальный
/// паттерн Apple (HIG tvOS, Tab Bar: 3–7 пунктов, у каждого подпись).
final class MainTabBarController: UITabBarController {

    override func viewDidLoad() {
        super.viewDidLoad()

        viewControllers = [
            tab(GamesTabView(), title: "Игры", image: "gamecontroller", tag: 0),
            tab(LibraryTabView(), title: "Библиотека", image: "books.vertical", tag: 1),
            tab(SessionsTabView(), title: "Компьютеры", image: "desktopcomputer", tag: 2),
            tab(ProfileTabView(), title: "Профиль", image: "person.crop.circle", tag: 3)
        ]

        // TAB-06: выбранный пункт запоминается между запусками.
        let saved = UserDefaults.standard.integer(forKey: "mainTab")
        if saved > 0, saved < (viewControllers?.count ?? 0) {
            selectedIndex = saved
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        UserDefaults.standard.set(selectedIndex, forKey: "mainTab")
    }

    private func tab<V: View>(_ root: V, title: String, image: String, tag: Int) -> UIViewController {
        // ВАЖНО: `.frame(maxWidth: .infinity, maxHeight: .infinity)` — без него
        // UIHostingController берёт собственный (контентный) размер SwiftUI, и
        // вкладка рисуется квадратным блоком по центру экрана вместо того,
        // чтобы растянуться на 1920x1080.
        let hosting = UIHostingController(
            rootView: root
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environmentObject(SessionController.shared)
        )
        hosting.tabBarItem = UITabBarItem(
            title: title,
            image: UIImage(systemName: image),
            tag: tag
        )
        hosting.view.backgroundColor = .black
        return hosting
    }
}