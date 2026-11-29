import SwiftUI

/// Full-screen streaming screen with video, metrics overlay, and session menu.
public struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController
    @FocusState private var menuFocused: Bool
    @State private var menuSelection = 0

    public init() {}

    public var body: some View {
        ZStack {
            // Video layer
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()

            // Metrics overlay
            if controller.metricsEnabled {
                VStack {
                    HStack {
                        MetricsOverlay(metrics: controller.streamMetrics)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(Theme.Spacing.lg)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Session menu
            if controller.streamMenuOpen {
                sessionMenu
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.easeOut(duration: Theme.Animation.fast), value: controller.metricsEnabled)
        .animation(.easeOut(duration: Theme.Animation.fast), value: controller.streamMenuOpen)
        .onAppear {
            if controller.streamMenuOpen {
                menuFocused = true
                menuSelection = 0
            }
        }
        .onChange(of: controller.streamMenuOpen) { _, open in
            if open {
                menuFocused = true
                menuSelection = 0
            }
        }
        .background { AppBackground() }
    }

    // MARK: - Session Menu
    private var sessionMenu: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                menuPanel
                    .padding(Theme.Spacing.xl)
            }
        }
    }

    private var menuPanel: some View {
        VStack(spacing: Theme.Spacing.md) {
            // Title
            Text("Меню сессии")
                .font(Theme.Font.title3)
                .foregroundStyle(Theme.Color.contentPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Divider()
                .overlay(Theme.Color.contentTertiary.opacity(0.3))

            // Menu items
            MenuButton(
                title: controller.metricsEnabled ? "Скрыть метрики" : "Показать метрики",
                systemImage: controller.metricsEnabled ? "chart.xyaxis.line" : "chart.xyaxis.line",
                isSelected: menuSelection == 0,
                action: { controller.toggleMetrics() }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 0 }
            }

            MenuButton(
                title: controller.videoFill ? "По экрану" : "Вписать",
                systemImage: controller.videoFill ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left",
                isSelected: menuSelection == 1,
                action: { controller.toggleVideoFill() }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 1 }
            }

            Divider()
                .overlay(Theme.Color.contentTertiary.opacity(0.3))

            MenuButton(
                title: "Выйти из игры",
                systemImage: "xmark.circle.fill",
                isSelected: menuSelection == 2,
                isDestructive: true,
                action: {
                    controller.closeStreamMenu()
                    controller.stopStream()
                }
            )
            .focused($menuFocused)
            .onChange(of: menuFocused) { _, focused in
                if focused { menuSelection = 2 }
            }
        }
        .padding(Theme.Spacing.lg)
        .frame(width: 420)
        .background(menuBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.xl))
        .shadow(color: .black.opacity(0.5), radius: 40, y: 20)
    }

    @ViewBuilder
    private var menuBackground: some View {
        if #available(tvOS 26.0, *) {
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .fill(.clear)
                .background(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.xl)
                        .fill(Color.black.opacity(0.35))
                )
        } else {
            RoundedRectangle(cornerRadius: Theme.Radius.xl)
                .fill(Theme.Color.glassRegular)
        }
    }
}

// MARK: - Metrics Overlay
private struct MetricsOverlay: View {
    let metrics: StreamMetrics

    var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            MetricItem(label: "Пинг", value: "\(metrics.ping) мс", color: pingColor(metrics.ping))
            MetricItem(label: "FPS", value: "\(metrics.fps)", color: fpsColor(metrics.fps))
            MetricItem(label: "Потери", value: "\(metrics.frameDrops)", color: metrics.frameDrops > 0 ? Theme.Color.warning : Theme.Color.success)
            MetricItem(label: "Разрешение", value: metrics.resolution, color: Theme.Color.contentSecondary)
        }
        .padding(Theme.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .fill(Theme.Color.glassRegular)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md)
                .stroke(Theme.Color.contentTertiary.opacity(0.2), lineWidth: 1)
        )
    }

    private func pingColor(_ ping: Int) -> Color {
        switch ping {
        case ..<50: return Theme.Color.success
        case 50..<100: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }

    private func fpsColor(_ fps: Int) -> Color {
        switch fps {
        case 55...: return Theme.Color.success
        case 30..<55: return Theme.Color.warning
        default: return Theme.Color.error
        }
    }
}

private struct MetricItem: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(label)
                .font(Theme.Font.caption1)
                .foregroundStyle(Theme.Color.contentTertiary)
            Text(value)
                .font(Theme.Font.callout.monospacedDigit().bold())
                .foregroundStyle(color)
        }
    }
}

// MARK: - Menu Button
private struct MenuButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    var isDestructive: Bool = false
    let action: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.md) {
                Image(systemName: systemImage)
                    .font(Theme.Font.title3)
                    .frame(width: 32)

                Text(title)
                    .font(Theme.Font.headline)

                Spacer()

                if isSelected {
                    Image(systemName: "chevron.right")
                        .font(Theme.Font.title3)
                        .foregroundStyle(Theme.Color.brand)
                }
            }
            .foregroundStyle(isDestructive ? Theme.Color.error : Theme.Color.contentPrimary)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, Theme.Spacing.md)
            .frame(minWidth: 360, minHeight: 64)
            .contentShape(Rectangle())
            .background {
                if isSelected || focused {
                    RoundedRectangle(cornerRadius: Theme.Radius.md)
                        .fill(isDestructive ? Theme.Color.error.opacity(0.15) : Theme.Color.brand.opacity(0.15))
                }
            }
        }
        .buttonStyle(.plain)
        .focused($focused)
        .fogFocusEffect(isFocused: focused)
    }
}
