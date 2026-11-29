import SwiftUI
import FogPlayCore

/// Экран фазы `.connecting`: честное состояние «Подключаемся к серверу».
///
/// Раньше между выбором сервера и появлением видео фаза `.connecting`
/// существовала, но своего экрана не имела — пользователь видел либо старый
/// каталог, либо чёрный экран. Здесь — понятное состояние: статус, индикатор
/// и возможность отменить (`stopStream`), чтобы нельзя было застрять.
///
/// Окно центрировано и не перехватывает фокус всего экрана: фокус по
/// умолчанию на кнопке отмены (FOCUS-06), назад уводит Menu (REMOTE-02).
struct ConnectingOverlay: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ZStack {
            AppBackground()
                .ignoresSafeArea()

            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: DS.gridSpacing) {
                ProgressView()
                    .scaleEffect(1.8, anchor: .center)

                Text("Подключаемся к серверу")
                    .font(DS.screenTitle)
                    .bold()

                Text(statusText)
                    .font(DS.body)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 720)

                ActionButton("Отмена", symbol: "xmark.circle", style: .plain) {
                    controller.stopStream()
                }
            }
            .padding(DS.safeInset)
            .frame(maxWidth: 640)
            .glassPanel(cornerRadius: DS.radiusPanel)
        }
    }

    private var statusText: String {
        let text = controller.statusText
        return text.isEmpty ? "Готовим сессию и устанавливаем связь…" : text
    }
}