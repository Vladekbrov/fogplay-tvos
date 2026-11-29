import UIKit
import SwiftUI
import FogPlayCore

/// Главное меню приложения — нативный `UITabBarController`.
///
/// Почему UIKit, а не самопальный таб-бар на SwiftUI: на tvOS система
/// сама ставит панель пунктов **сверху**, даёт системное размытие,
/// фокусное поведение, анимацию наведения и подписи — это официальный
/// паттерн Apple (HIG tvOS, Tab Bar: 3–7 пунктов, у каждого подпись,
/// панель сверху, полупрозрачная). Дублировать это на SwiftUI значит
/// получить кривое фокусное поведение и ненативную анимацию.
///
/// Содержимое вкладок — SwiftUI-экраны в `UIHostingController`.
final class MainTabBarController: UITabBarController {

    override func viewDidLoad() {
        super.viewDidLoad()

        viewControllers = [
            makeTab(GamesTabView(), title: "Игры", image: "gamecontroller", tag: 0),
            makeTab(LibraryTabView(), title: "Библиотека", image: "books.vertical", tag: 1),
            // Короткие подписи: на 10 футах длинное слово на пункте таб-бара
            // читается хуже и чаще обрезается (TAB-04, DISTANCE-01). Вкладка
            // показывает активные сессии, поэтому подпись короче и честнее.
            makeTab(SessionsTabView(), title: "Сессии", image: "desktopcomputer", tag: 2),
            makeTab(ProfileTabView(), title: "Профиль", image: "person.crop.circle", tag: 3)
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

    private func makeTab<V: View>(_ root: V, title: String, image: String, tag: Int) -> UIViewController {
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