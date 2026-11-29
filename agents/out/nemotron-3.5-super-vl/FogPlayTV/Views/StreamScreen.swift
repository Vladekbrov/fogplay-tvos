import SwiftUI

/// Fullscreen stream player with metrics overlay and session menu.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }

            if controller.metricsEnabled {
                metricsOverlay
            }

            if controller.streamMenuOpen {
                streamMenu
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            AppBackground()
        }
        .ignoresSafeArea()
    }

    // MARK: - Metrics overlay

    @ViewBuilder
    private var metricsOverlay: some View {
        VStack {
            HStack(spacing: Theme.smallSpacing) {
                metricCell("Пинг", value: "\(controller.streamMetrics.ping) мс")
                metricCell("FPS", value: "\(controller.streamMetrics.fps)")
                metricCell("Потери", value: "\(controller.streamMetrics.frameDrops)")
                metricCell("Разрешение", value: controller.streamMetrics.resolution)
            }
            .padding(Theme.smallSpacing)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
        }
        .padding(Theme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    @ViewBuilder
    private func metricCell(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)
            Text(value)
                .font(.system(Theme.bodyFont, design: .monospaced))
                .foregroundStyle(Theme.primaryText)
        }
    }

    // MARK: - Session menu

    @ViewBuilder
    private var streamMenu: some View {
        VStack(spacing: Theme.smallSpacing) {
            menuButton(
                title: controller.metricsEnabled ? "Скрыть метрики" : "Показать метрики",
                icon: controller.metricsEnabled ? "chart.bar.fill" : "chart.bar",
                action: { controller.toggleMetrics() }
            )

            menuButton(
                title: controller.videoFill ? "Заполнить экран" : "Соотношение сторон",
                icon: controller.videoFill ? "expand" : "compress",
                action: { controller.toggleVideoFill() }
            )

            DestructiveButton(action: {
                controller.closeStreamMenu()
                controller.stopStream()
            }) {
                Label("Завершить сессию", systemImage: "power")
            }
            .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        }
        .padding(Theme.spacing)
        .frame(maxWidth: Theme.minFocusWidth * 2.5)
        .background(menuBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius))
    }

    @ViewBuilder
    private func menuButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
        }
        .frame(minWidth: Theme.minFocusWidth, minHeight: Theme.minFocusHeight)
        .focusableStyle()
    }

    private var menuBackground: some View {
        Group {
            if #available(tvOS 26, *) {
                Rectangle()
                    .fill(.glass)
                    .overlay(Color.black.opacity(0.35))
            } else {
                Rectangle()
                    .fill(.ultraThinMaterial)
            }
        }
    }
}
