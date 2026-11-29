import SwiftUI

/// Пункт главного меню.
///
/// По `tvos-design` TAB-04 у каждого пункта есть текстовая подпись (только
/// иконка на телевизоре недостаточно), TAB-01 — панель сверху.
enum MainTab: String, CaseIterable, Identifiable {
    case games, library, sessions, profile

    var id: String { rawValue }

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

/// Панель разделов — одна закруглённая «пилюля».
///
/// Контейнер пилюли — системный материал (`glassPanel`: на tvOS 26 настоящее
/// Liquid Glass, на 17–25 — ультратолстый материал), поэтому фон определяет
/// система, а не ручная подложка (официальная рекомендация Apple «reduce your
/// use of custom backgrounds in controls and navigation elements»).
///
/// Пункты распределены по ширине, у каждого иконка и подпись, выбранный
/// залит акцентом МТС. Выбор пункта запоминается между запусками (TAB-06).
struct TabPill: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases) { tab in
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
                    .foregroundStyle(selection == tab ? .white : DS.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        selection == tab ? DS.brand.opacity(0.92) : Color.clear,
                        in: Capsule()
                    )
                    .accessibilityLabel(tab.title)
                }
                .buttonStyle(.card)
            }
        }
        .padding(6)
        .glassPanel(cornerRadius: DS.radiusPill)
    }
}