import SwiftUI

/// Стиль кнопки действия.
///
/// По официальному документу Apple «Adopting Liquid Glass»: вместо того чтобы
/// создавать кнопки с собственными стеклянными эффектами, нужно использовать
/// системные стили кнопок — `PrimitiveButtonStyle.glass` и `.glassProminent`
/// (tvOS 26). На tvOS 17–25 — стандартные `bordered`/`borderedProminent`
/// с capsule-формой (`buttonBorderShape`, доступен и в старых версиях).
///
/// Размер кнопки задаётся через `buttonSizing(.flexible)` (рекомендация
/// tvOS 26 Release Notes), а не через `.frame(maxWidth: .infinity)` в label.
enum ActionButtonStyle {
    /// Обычное действие.
    case plain
    /// Главное действие экрана (акцент МТС).
    case prominent
    /// Разрушающее действие.
    case destructive
}

struct ActionButton: View {
    let title: String
    var symbol: String?
    let style: ActionButtonStyle
    let action: () -> Void

    init(_ title: String,
         symbol: String? = nil,
         style: ActionButtonStyle = .plain,
         action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.style = style
        self.action = action
    }

    var body: some View {
        if #available(tvOS 26, *) {
            glassButton
        } else {
            fallbackButton
        }
    }

    /// tvOS 26: системные glass-стили кнопок — никакого ручного стекла.
    @available(tvOS 26, *)
    private var glassButton: some View {
        Group {
            if style == .prominent {
                Button(action: action) { label }
                    .buttonStyle(.glassProminent)
            } else if style == .destructive {
                Button(role: .destructive, action: action) { label }
                    .buttonStyle(.glass)
                    .tint(DS.destructive)
            } else {
                Button(action: action) { label }
                    .buttonStyle(.glass)
            }
        }
        .buttonSizing(.flexible)
    }

    /// tvOS 17–25: стандартные bordered-стили с capsule-формой.
    private var fallbackButton: some View {
        Group {
            if style == .prominent {
                Button(action: action) { label }
                    .buttonStyle(.borderedProminent)
                    .tint(DS.brand)
            } else if style == .destructive {
                Button(role: .destructive, action: action) { label }
                    .buttonStyle(.bordered)
                    .tint(DS.destructive)
            } else {
                Button(action: action) { label }
                    .buttonStyle(.bordered)
            }
        }
        .buttonBorderShape(.capsule)
    }

    @ViewBuilder
    private var label: some View {
        if let symbol {
            Label(title, systemImage: symbol)
                .font(DS.body)
        } else {
            Text(title)
                .font(DS.body)
        }
    }
}