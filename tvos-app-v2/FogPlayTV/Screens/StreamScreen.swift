import SwiftUI
import FogPlayCore

/// Экран подключения: заказ создан, сервер выделяет машину.
///
/// Раньше этой фазы не было видно — пользователь видел старый каталог или
/// чёрный экран. Теперь есть статус, индикатор и возможность отменить.
struct ConnectingScreen: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        VStack(spacing: 28) {
            ProgressView()
                .scaleEffect(1.8)

            Text("Подключаемся к серверу")
                .font(Theme.screenTitle)
                .bold()
                .focusable(true)

            Text(store.statusText.isEmpty ? "Готовим сессию и устанавливаем связь…" : store.statusText)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 720)
                .focusable(true)

            Button("Отмена") { store.stopStream() }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.safeInset)
    }
}

/// Экран стрима: видео на весь экран, поверх — метрики и меню сессии
/// по кнопке «Назад» на пульте.
struct StreamScreen: View {
    @EnvironmentObject private var store: SessionStore
    @FocusState private var focused: MenuItem?

    private enum MenuItem: Hashable {
        case metrics, fill, exit
    }

    var body: some View {
        ZStack {
            VideoSurface(fill: store.videoFill) { view in
                store.attachVideoView(view)
            }
            .ignoresSafeArea()

            if store.metricsEnabled { metrics }
            if store.streamMenuOpen { menu }
        }
        .onChange(of: store.streamMenuOpen) { opened in
            focused = opened ? .metrics : nil
        }
    }

    // MARK: - Метрики

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("Пинг", store.streamMetrics.ping > 0 ? "\(store.streamMetrics.ping) мс" : "—")
            row("FPS", "\(store.streamMetrics.fps)")
            row("Дропы кадров", "\(store.streamMetrics.frameDrops)")
            row("Разрешение",
                store.streamMetrics.resolution.isEmpty ? "—" : store.streamMetrics.resolution)
        }
        .font(Theme.body)
        .padding(28)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous))
        .padding(.top, Theme.safeInset)
        .padding(.leading, Theme.safeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(spacing: 28) {
            Text(title)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 240, alignment: .leading)
            Text(value)
                .bold()
                .monospacedDigit()
        }
    }

    // MARK: - Меню сессии

    private var menu: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Text("Сессия")
                    .font(Theme.screenTitle)
                    .bold()
                    .focusable(true)

                VStack(spacing: 20) {
                    menuButton(
                        store.metricsEnabled ? "Метрики на экране: вкл" : "Метрики на экране: выкл",
                        symbol: "chart.bar.fill",
                        item: .metrics
                    ) { store.toggleMetrics() }

                    menuButton(
                        store.videoFill ? "Масштаб: весь экран" : "Масштаб: по рамке",
                        symbol: store.videoFill
                            ? "arrow.down.right.and.arrow.up.left"
                            : "arrow.up.left.and.arrow.down.right",
                        item: .fill
                    ) { store.toggleVideoFill() }

                    Button(role: .destructive) {
                        store.closeStreamMenu()
                        store.stopStream()
                    } label: {
                        Label("Выйти из сессии", systemImage: "power")
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .font(Theme.body)
                    .frame(maxWidth: .infinity)
                    .focused($focused, equals: .exit)
                }
                .frame(width: 640)

                Text("Закрыть — кнопка «Назад» на пульте")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .focusable(true)
            }
            .padding(30)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous))
        }
    }

    private func menuButton(_ title: String, symbol: String, item: MenuItem,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .font(Theme.body)
        .frame(maxWidth: .infinity)
        .focused($focused, equals: item)
    }
}