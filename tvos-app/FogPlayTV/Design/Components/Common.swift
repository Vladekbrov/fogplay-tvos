import SwiftUI

/// Заголовок секции с необязальным действием справа.
///
/// Единый стиль заголовков всех экранов: одна типографика, один ритм,
/// одно правило — заголовок не конкурирует с контентом (DISTANCE-03).
struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var action: (title: String, symbol: String, handler: () -> Void)?

    init(_ title: String, subtitle: String? = nil,
         action: (title: String, symbol: String, handler: () -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.gridSpacing) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(DS.sectionTitle)
                    .fontWeight(.semibold)
                if let subtitle {
                    Text(subtitle)
                        .font(DS.secondary)
                        .foregroundStyle(DS.textSecondary)
                }
            }

            Spacer(minLength: DS.gridSpacing)

            if let action {
                ActionButton(action.title, symbol: action.symbol, style: .plain) {
                    action.handler()
                }
            }
        }
        .focusable(true)
    }
}

/// Плашка-тег: смысл передаётся И текстом, И цветом — никогда только цветом
/// (FOCUS-01 / ACCESS-01).
struct Tag: View {
    let text: String
    var symbol: String?
    var tint: Color = DS.textSecondary

    init(_ text: String, symbol: String? = nil, tint: Color = DS.textSecondary) {
        self.text = text
        self.symbol = symbol
        self.tint = tint
    }

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
            }
            Text(text)
        }
        .font(DS.badge)
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.28), in: Capsule())
        .accessibilityLabel(text)
    }
}

/// Группа чипов фильтра («Все / Да / Нет»).
///
/// Выбор передаётся и стилем кнопки, и цветом (FOCUS-01). Разные стили кнопок
/// нельзя выбрать тернарником — тип не выводится, поэтому ветви через `Group`.
///
/// Компонент не знает о домене: экран передаёт подписи и индекс выбора,
/// поэтому слой Design не зависит от слоя App.
struct FilterChips: View {
    let title: String
    let options: [String]
    let selectedIndex: Int
    let onChange: (Int) -> Void

    init(title: String, options: [String], selectedIndex: Int,
         onChange: @escaping (Int) -> Void) {
        self.title = title
        self.options = options
        self.selectedIndex = selectedIndex
        self.onChange = onChange
    }

    var body: some View {
        HStack(spacing: DS.gridSpacing) {
            Text(title)
                .font(DS.body)
                .frame(width: 320, alignment: .leading)

            HStack(spacing: 12) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, label in
                    chip(label, selected: index == selectedIndex) {
                        onChange(index)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func chip(_ label: String,
                      selected: Bool,
                      action: @escaping () -> Void) -> some View {
        Group {
            if selected {
                Button(action: action) {
                    Text(label)
                        .font(DS.secondary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(DS.brand)
            } else {
                Button(action: action) {
                    Text(label)
                        .font(DS.secondary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
            }
        }
    }
}