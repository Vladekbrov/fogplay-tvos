import SwiftUI

/// Карточка быстрого выбора сервера (лучшая цена / выбор геймеров / мощный).
///
/// Это функциональный элемент управления — нажатие начинает игру, поэтому
/// здесь уместно Liquid Glass. На tvOS 26 стекло даёт системный стиль кнопки
/// (официальная рекомендация Apple: «instead of creating buttons with custom
/// Liquid Glass effects… use the button style APIs»), на tvOS 17–25 —
/// ультратолстый материал как фолбэк.
///
/// Стекло идёт последним модификатором, после layout (порядок критичен).
struct AutoPickCard: View {
    let title: String
    let description: String
    let symbol: String
    /// Цена подбором; `nil` — подбор недоступен («нет в наличии»).
    let price: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.cardPadding) {
                Image(systemName: symbol)
                    .font(DS.sectionTitle)
                    .foregroundStyle(DS.brand)
                    .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 8) {
                    Text(title.uppercased())
                        .font(DS.cardTitle)
                    Text(description)
                        .font(DS.secondary)
                        .foregroundStyle(DS.textSecondary)
                        .lineLimit(2)
                        .frame(height: 44, alignment: .topLeading)
                }

                Spacer(minLength: DS.cardPadding)

                if let price {
                    Text(price)
                        .font(DS.sectionTitle)
                        .bold()
                        .monospacedDigit()
                } else {
                    Text("нет в наличии")
                        .font(DS.secondary)
                        .foregroundStyle(DS.textSecondary)
                }
            }
            .padding(DS.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            // FOCUS-05: цель не меньше 250×150 pt.
            .frame(minHeight: DS.cardMinHeight)
            .modifier(GlassOrMaterial(cornerRadius: DS.radiusCard))
        }
        .buttonStyle(.card)
        .disabled(price == nil)
        .accessibilityLabel(price == nil ? "\(title), нет в наличии" : "\(title), \(price ?? "")")
    }
}

/// Строка сервера во всю ширину — как на сайте: слева имя, теги и CPU/GPU,
/// справа пинг и цена.
///
/// Строка — контент (материал/подложка), не стекло: `liquid-glass` — стекло
/// только для функциональных элементов, списки и карточки остаются на
/// стандартных материалах.
struct ServerRow: View {
    let name: String
    let tags: [Tag]
    let cpu: String
    let gpu: String
    /// Пинг в мс; `nil` — неизвестен.
    let ping: Int?
    let price: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: DS.gridSpacing) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(name.uppercased())
                        .font(DS.cardTitle)

                    if !tags.isEmpty {
                        HStack(spacing: 8) { ForEach(tags, id: \.text) { $0 } }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        spec("CPU", cpu)
                        spec("GPU", gpu)
                    }
                }

                Spacer(minLength: DS.gridSpacing)

                VStack(alignment: .trailing, spacing: 14) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ПИНГ")
                            .font(DS.badge)
                            .foregroundStyle(DS.textSecondary)
                        Text(pingText)
                            .font(DS.sectionTitle)
                            .bold()
                            .monospacedDigit()
                            .foregroundStyle(pingColor)
                    }
                    Text(price)
                        .font(DS.sectionTitle)
                        .bold()
                        .monospacedDigit()
                }
            }
            .padding(DS.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                DS.cardBackground,
                in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
            )
        }
        .buttonStyle(.card)
        .accessibilityLabel("\(name), пинг \(pingText)")
    }

    private func spec(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(DS.secondary)
                .foregroundStyle(DS.textSecondary)
            Text(value)
                .font(DS.secondary)
                .lineLimit(1)
        }
    }

    private var pingText: String {
        ping.map { "\($0) мс" } ?? "—"
    }

    /// Высокий пинг — предупреждающим цветом, но состояние также читается
    /// из самой цифры и метки (никогда не только цветом — FOCUS-01).
    private var pingColor: Color {
        guard let ping else { return DS.textPrimary }
        return ping > 100 ? DS.warning : DS.positive
    }
}