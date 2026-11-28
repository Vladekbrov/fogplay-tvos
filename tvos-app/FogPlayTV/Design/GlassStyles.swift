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
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat = Design.radiusPanel,
                    tint: Color? = nil,
                    interactive: Bool = false) -> some View {
        if #available(tvOS 26, *) {
            let glass: Glass = {
                var base: Glass = .regular
                if let tint = tint { base = base.tint(tint) }
                return interactive ? base.interactive() : base
            }()
            self.glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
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
        glassPanel(cornerRadius: Design.radiusPill, tint: tint, interactive: interactive)
    }

    /// Тонкое стекло для плашек поверх контента (бейджи на обложжке).
    @ViewBuilder
    func glassBadge() -> some View {
        if #available(tvOS 26, *) {
            self.glassEffect(.clear, in: .circle)
        } else {
            self.background(.ultraThinMaterial, in: Circle())
        }
    }
}

/// Группировка стеклянных элементов: GlassEffectContainer на tvOS 26,
/// обычный контейнер — на старых системах (стекло не может сэмплировать
/// другое стекло, поэтому группировка обязательна).
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(spacing: CGFloat = Design.gridSpacing, @ViewBuilder content: () -> Content) {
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