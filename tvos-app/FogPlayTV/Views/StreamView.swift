import SwiftUI
import FogPlayCore

/// Экран стрима: видео на весь экран, поверх — метрики (по включению) и
/// меню по кнопке «Назад» на пульте.
///
/// Ввод с геймпада/Siri Remote идёт мимо UI (`GameControllerInput` →
/// data channel), здесь — только отображение. Диагностических кнопок и
/// полей на экране намеренно нет: всё лишнее уехало в «Журнал».
///
/// Оформление — по навыкам `tvos-design` и `liquid-glass`: типографика и
/// геометрия из `Design`, стекло только у функциональных оверлеев поверх
/// медиа, фокусное состояние кнопкам даёт система (FOCUS-01), а кнопка
/// «Назад» всегда закрывает меню (REMOTE-02 — перехват в `RootView`).
struct StreamView: View {
    @EnvironmentObject private var controller: SessionController

    /// «Уменьшение прозрачности»: вместо стекла — сплошная подложка.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Пункт меню под фокусом: при открытии фокус сразу встаёт на первую
    /// кнопку (FOCUS-06) — иначе меню появляется без видимого фокуса и
    /// непонятно, куда жать.
    @FocusState private var focusedItem: MenuItem?

    private enum MenuItem: Hashable {
        case metrics
        case fill
        case exit
    }

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()

            if controller.metricsEnabled {
                metricsOverlay
            }

            if controller.streamMenuOpen {
                streamMenu
            }
        }
        .onChange(of: controller.streamMenuOpen) { opened in
            focusedItem = opened ? .metrics : nil
        }
    }

    // MARK: - Метрики

    /// Диагностика поверх видео: слева сверху, внутри безопасной зоны
    /// (DISTANCE-06). Панель — функциональный оверлей над медиа, поэтому ей
    /// положено стекло: на tvOS 26 прозрачный вариант `.clear` (навык
    /// `liquid-glass`: clear — только над видео), на tvOS 17–25 — плотный
    /// материал.
    private var metricsOverlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            metricRow("Пинг", "\(controller.streamMetrics.ping) мс")
            metricRow("FPS", "\(controller.streamMetrics.fps)")
            metricRow("Дропы кадров", "\(controller.streamMetrics.frameDrops)")
            metricRow("Разрешение", controller.streamMetrics.resolution.isEmpty
                ? "—" : controller.streamMetrics.resolution)
        }
        .font(Design.body)
        .padding(.horizontal, 28)
        .padding(.vertical, 22)
        .modifier(MediaGlass(cornerRadius: Design.radiusPanel, opaque: reduceTransparency))
        .padding(.top, Design.safeInset)
        .padding(.leading, Design.safeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func metricRow(_ title: String, _ value: String) -> some View {
        HStack(spacing: 16) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 190, alignment: .leading)
            Text(value)
                .bold()
                .monospacedDigit()
        }
    }

    // MARK: - Меню сессии (кнопка «Назад»)

    /// Меню сессии поверх стрима. Открывается и закрывается кнопкой «Назад»
    /// на пульте (REMOTE-02, перехват — в `RootView.onExitCommand`), поэтому
    /// фокус внутри меню не запирается (FOCUS-08).
    private var streamMenu: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            VStack(spacing: 32) {
                Text("Сессия")
                    .font(Design.screenTitle)
                    .bold()

                VStack(spacing: 20) {
                    menuButton(
                        controller.metricsEnabled
                            ? "Метрики на экране: вкл"
                            : "Метрики на экране: выкл",
                        symbol: "chart.bar.fill",
                        item: .metrics
                    ) {
                        controller.toggleMetrics()
                    }

                    menuButton(
                        controller.videoFill
                            ? "Масштаб: весь экран"
                            : "Масштаб: по рамке",
                        symbol: controller.videoFill
                            ? "arrow.down.right.and.arrow.up.left"
                            : "arrow.up.left.and.arrow.down.right",
                        item: .fill
                    ) {
                        controller.toggleVideoFill()
                    }

                    Button(role: .destructive) {
                        controller.closeStreamMenu()
                        controller.stopStream()
                    } label: {
                        Label("Выйти из сессии", systemImage: "power")
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .font(Design.body)
                    .frame(maxWidth: .infinity)
                    .focused($focusedItem, equals: .exit)
                }
                .frame(width: 620)

                Text("Закрыть — кнопка «Назад» на пульте")
                    .font(Design.secondary)
                    .foregroundStyle(.secondary)
            }
            .padding(48)
            .glassPanel(cornerRadius: Design.radiusPanel)
        }
    }

    private func menuButton(_ title: String, symbol: String, item: MenuItem,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .font(Design.body)
        .frame(maxWidth: .infinity)
        .focused($focusedItem, equals: item)
    }
}

/// Стекло поверх видео для панели метрик.
///
/// По навыку `liquid-glass` прозрачное стекло (`.clear`) уместно только над
/// медиа, поэтому на tvOS 26 берём именно его плюс приглушение 35 % — кадр
/// стрима бывает ярким, и цифры должны читаться (DISTANCE-02). На tvOS 17–25
/// — плотный материал, как в `glassPanel`. При «уменьшении прозрачности»
/// стекла нет вовсе: сплошная тёмная подложка.
private struct MediaGlass: ViewModifier {
    let cornerRadius: CGFloat
    /// Системная настройка «уменьшение прозрачности»: стекло не подходит,
    /// нужна сплошная подложка.
    let opaque: Bool

    private var panel: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        Group {
            if opaque {
                content.background(Color.black.opacity(0.82), in: panel)
            } else if #available(tvOS 26, *) {
                content
                    .background(Color.black.opacity(0.35), in: panel)
                    .glassEffect(.clear, in: .rect(cornerRadius: cornerRadius))
            } else {
                content.background(.ultraThickMaterial, in: panel)
            }
        }
    }
}