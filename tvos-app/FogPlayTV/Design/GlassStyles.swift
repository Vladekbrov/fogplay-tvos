import SwiftUI

/// Liquid Glass (tvOS 26) с корректным фолбэком на материалы (tvOS 17–18).
///
/// Правила из навыка `liquid-glass`:
/// - стекло — только для функциональных элементов управления (панели,
///   оверлеи, фильтры), НЕ для контента (карточки, списки);
/// - на tvOS кнопки и картинки получают стекло от системы при фокусе —
///   вручную его туда не добавляем;
/// - всегда `#available(tvOS 26, *)` + фолбэк на материалы;
/// - модификатор идёт ПОСЛЕ layout-модификаторов.
extension View {

    /// Стеклянная панель (оверлей/меню/фильтры): tvOS 26 — настоящее
    /// Liquid Glass, иначе ультратолстый материал.
    ///
    /// ACCESS-06: при «уменьшении прозрачности» кастомное стекло
    /// заменяется плотной непрозрачной плашкой (системные компоненты
    /// делают это сами, кастомные — нет).
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat = DS.radiusPanel,
                    tint: Color? = nil,
                    interactive: Bool = false) -> some View {
        if #available(tvOS 26, *) {
            @Environment(\.accessibilityReduceTransparency) var reduceTransparency
            if reduceTransparency {
                self.background(
                    Color(white: 0.16),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
            } else {
                let glass: Glass = {
                    var base: Glass = .regular
                    if let tint = tint { base = base.tint(tint) }
                    return interactive ? base.interactive() : base
                }()
                self.glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            self.background(
                .ultraThickMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
    }

    /// Стеклянная «пилюля» (кнопки-действия, чипы фильтров).
    @ViewBuilder
    func glassPill(tint: Color? = nil, interactive: Bool = true) -> some View {
        glassPanel(cornerRadius: DS.radiusPill, tint: tint, interactive: interactive)
    }
}

/// Группировка стеклянных элементов: GlassEffectContainer на tvOS 26,
/// обычный контейнер — на старых системах.
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(spacing: CGFloat = DS.gridSpacing, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(tvOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

/// Системное Liquid Glass с корректным фолбэком.
///
/// По официальному документу Apple «Adopting Liquid Glass» кастомное стекло
/// применяется только к самым важным функциональным элементам, системные
/// компоненты принимают материал сами. Здесь — единая точка для тех немногих
/// мест, где собственный стеклянный элемент оправдан (карточки быстрого
/// выбора).
///
/// - `#available(tvOS 26, *)`: настоящее Liquid Glass.
/// - Иначе: ультратолстый материал (контент-слой, стекло не имитируем).
/// - При «уменьшении прозрачности» (ACCESS-06): сплошная подложка — системные
///   компоненты адаптируются сами, кастомные обязаны.
/// - Модификатор идёт ПОСЛЕ layout-модификаторов (порядок критичен).
struct GlassOrMaterial: ViewModifier {
    let cornerRadius: CGFloat
    /// Интерактивное стекло реагирует на фокус (рекомендация Apple).
    var interactive: Bool = true

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(tvOS 26, *) {
            if reduceTransparency {
                content.background(DS.surfaceRaised, in: shape)
            } else {
                let glass: Glass = interactive ? .regular.interactive() : .regular
                content.glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            content.background(.ultraThickMaterial, in: shape)
        }
    }
}