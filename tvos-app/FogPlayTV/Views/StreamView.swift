import SwiftUI
import FogPlayCore

/// Экран стрима: видео на весь экран, поверх — метрики (по включению) и
/// меню по кнопке «Назад» на пульте.
///
/// Ввод с геймпада/Siri Remote идёт мимо UI (`GameControllerInput` →
/// data channel), здесь — только отображение. Диагностических кнопок и
/// полей на экране намеренно нет: всё лишнее уехало в «Журнал».
struct StreamView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var menuOpen = false

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()

            if controller.metricsEnabled {
                metricsOverlay
            }

            if menuOpen {
                streamMenu
            }
        }
        // Кнопка «Назад»/Menu на пульте открывает и закрывает меню сессии.
        .onExitCommand {
            menuOpen.toggle()
        }
    }

    // MARK: - Метрики

    private var metricsOverlay: some View {
        VStack(alignment: .leading, spacing: 6) {
            metricRow("Пинг", "\(controller.streamMetrics.ping) мс")
            metricRow("FPS", "\(controller.streamMetrics.fps)")
            metricRow("Дропы кадров", "\(controller.streamMetrics.frameDrops)")
            metricRow("Разрешение", controller.streamMetrics.resolution.isEmpty
                ? "—" : controller.streamMetrics.resolution)
        }
        .font(.callout.monospaced())
        .padding(18)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func metricRow(_ title: String, _ value: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
                .bold()
        }
    }

    // MARK: - Меню сессии (кнопка «Назад»)

    private var streamMenu: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Text("Сессия")
                    .font(.title2)
                    .bold()

                Button(controller.metricsEnabled ? "Метрики на экране: вкл" : "Метрики на экране: выкл") {
                    controller.toggleMetrics()
                }
                .buttonStyle(.bordered)

                Button(controller.videoFill ? "Масштаб: весь экран" : "Масштаб: по рамке") {
                    controller.toggleVideoFill()
                }
                .buttonStyle(.bordered)

                Button("Выйти из сессии", role: .destructive) {
                    menuOpen = false
                    controller.stopStream()
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)

                Text("Закрыть — кнопка «Назад» на пульте")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(60)
            .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        }
    }
}