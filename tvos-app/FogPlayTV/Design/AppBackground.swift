import SwiftUI

/// Фон приложения: чёрно-красный градиент + красные glow-круги.
///
/// Взято из Android TV-версии клиента (`activity_tv.xml` в APK): тёмная
/// база, круг 900pt справа сверху и круг 1400pt слева снизу, оба цвета
/// МТС `#ff0032` с прозрачностью 27% и размытием. Поверх — чёрно-красный
/// градиент, чтобы фон не был плоским чёрным.
///
/// ВАЖНО: основа view — Shape (градиент), а не ZStack. ZStack внутри фона
/// принимал размер своих детей (круги 900×900 и 1400×1400 с offset'ами),
/// становился больше экрана и сломал геометрию всей раскладки: контент
/// центрировался и уезжал за верхний край (панель вкладок была на y = -129).
/// Shape заполняет предложенный размер, overlay'и позиционируются от него.
struct AppBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.03, green: 0.02, blue: 0.03),
                Color(red: 0.20, green: 0.03, blue: 0.08),
                Color(red: 0.05, green: 0.02, blue: 0.04)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            Circle()
                .fill(DS.brandGlow)
                .frame(width: 900, height: 900)
                .offset(x: 620, y: -460)
                .blur(radius: 60)
        }
        .overlay {
            Circle()
                .fill(DS.brandGlow)
                .frame(width: 1400, height: 1400)
                .offset(x: -700, y: 560)
                .blur(radius: 80)
        }
    }
}