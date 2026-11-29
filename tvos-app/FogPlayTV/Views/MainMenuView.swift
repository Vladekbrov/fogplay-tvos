import SwiftUI
import FogPlayCore

/// Пункты главного меню: Игры / Я играл / Компьютеры / Профиль.
enum MainTab: String, CaseIterable {
    case games, library, sessions, profile

    var title: String {
        switch self {
        case .games: return "Игры"
        case .library: return "Я играл"
        case .sessions: return "Компьютеры"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .games: return "gamecontroller"
        case .library: return "books.vertical"
        case .sessions: return "desktopcomputer"
        case .profile: return "person.crop.circle"
        }
    }
}

/// Главное меню приложения.
///
/// Каркас — чистый SwiftUI (без `UITabBarController`): на tvOS
/// `UIViewControllerRepresentable` берёт размер из `preferredContentSize`
/// контроллера, поэтому UIKit-каркас рисовался прямоугольником по центру
/// экрана («меню в рамке»). SwiftUI-верстка внутри `WindowGroup` всегда
/// занимает окно целиком.
///
/// Панель пунктов — одна закруглённая «пилюля» на системном материале,
/// как в ранних сборках: у каждого пункта иконка и подпись, выбранный
/// подсвечен акцентом МТС. Выбранный пункт запоминается между запусками.
struct MainMenuView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var tab: MainTab = .games

    var body: some View {
        // ВАЖНО: `.frame(maxWidth: .infinity, maxHeight: .infinity)` — на самом
        // VStack, а не на внутреннем Group. Иначе VStack становится выше
        // экрана, ZStack центрирует его, и верх (пилюля вкладок) уезжает за
        // верхний край экрана — пилюли не видно, а контент срезан сверху.
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                TopTabBar(selection: $tab)
                    .padding(.horizontal, 60)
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
                // Заполнение и на VStack, и на Group: без него Group берёт
                // свою идеальную высоту (контент вкладки выше экрана),
                // VStack переполняется, ZStack центрирует его — и панель
                // вкладок уезжает за верхний край экрана (y = -129).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            controller.refreshActiveSessions()
            let saved = UserDefaults.standard.string(forKey: "mainTab") ?? ""
            if let restored = MainTab(rawValue: saved) { tab = restored }
        }
    }
}

/// Панель пунктов главного меню — одна закруглённая пилюля.
struct TopTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                    UserDefaults.standard.set(tab.rawValue, forKey: "mainTab")
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.icon)
                            .font(DS.cardSubtitle)
                        Text(tab.title)
                            .font(DS.secondary)
                    }
                    .foregroundStyle(selection == tab ? .white : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        selection == tab ? DS.brand.opacity(0.9) : Color.clear,
                        in: Capsule()
                    )
                    .accessibilityLabel(tab.title)
                }
                .buttonStyle(.card)
            }
        }
        .padding(6)
        .background(.ultraThickMaterial, in: Capsule())
    }
}