import SwiftUI

/// Фон приложения: чёрно-красный градиент + красные glow-круги.
///
/// Взято из Android TV-версии клиента (`activity_tv.xml` в APK): тёмная
/// база, круг 900pt справа сверху и круг 1400pt слева снизу, оба цвета
/// МТС `#ff0032` с прозрачностью 27% и размытием. Поверх — чёрно-красный
/// градиент, чтобы фон не был плоским чёрным.
struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.03, green: 0.02, blue: 0.03),
                    Color(red: 0.20, green: 0.03, blue: 0.08),
                    Color(red: 0.05, green: 0.02, blue: 0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(DS.brandGlow)
                .frame(width: 900, height: 900)
                .offset(x: 620, y: -460)
                .blur(radius: 60)

            Circle()
                .fill(DS.brandGlow)
                .frame(width: 1400, height: 1400)
                .offset(x: -700, y: 560)
                .blur(radius: 80)
        }
    }
}