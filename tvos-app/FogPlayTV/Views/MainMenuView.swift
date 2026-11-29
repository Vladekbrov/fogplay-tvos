import SwiftUI
import FogPlayCore

/// Главное меню приложения.
///
/// Каркас — чистый SwiftUI (без `UITabBarController`): на tvOS
/// `UIViewControllerRepresentable` берёт размер из `preferredContentSize`
/// контроллера, поэтому UIKit-каркас рисовался прямоугольником по центру
/// экрана («меню в рамке»). SwiftUI-верстка внутри `WindowGroup` всегда
/// занимает окно целиком.
///
/// Фон — модификатором `.background`, НЕ `ZStack`: ZStack принимает размер
/// union своих детей, и фон с glow-кругами раздувал стек далеко за экран —
/// контент центрировался и уезжал за верхний край (пилюля была на y = −129).
/// VStack остаётся корневым view и заполняет окно, фон рисуется позади.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var tab: MainTab = .games

    var body: some View {
        VStack(spacing: 0) {
            TabPill(selection: $tab)
                .padding(.horizontal, DS.safeInset)
                .padding(.top, 24)
                .padding(.bottom, 12)

            Group {
                switch tab {
                case .games:
                    GamesTabView()
                case .library:
                    LibraryTabView()
                case .sessions:
                    SessionsTabView()
                case .profile:
                    ProfileTabView()
                }
            }
            // Заполнение и на VStack, и на Group: без заполнения Group берёт
            // свою идеальную высоту (контент вкладки выше экрана),
            // VStack переполняется и панель вкладок уезжает за верхний край.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .onAppear {
            controller.refreshActiveSessions()
            // TAB-06: выбранный пункт запоминается между запусками.
            let saved = UserDefaults.standard.string(forKey: "mainTab") ?? ""
            if let restored = MainTab(rawValue: saved) { tab = restored }
        }
    }
}