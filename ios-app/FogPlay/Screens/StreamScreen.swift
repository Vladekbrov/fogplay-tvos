import SwiftUI
import FogPlayCore

/// Экран подключения — прелоадер концепта: круги-фон, спиннер, статус
/// фазы и отмена.
struct ConnectingScreen: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        ZStack {
            AppBackground().ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .stroke(Theme.tint.opacity(0.25), lineWidth: 2)
                        .frame(width: 160, height: 160)
                    Circle()
                        .stroke(Theme.iosIndigo.opacity(0.25), lineWidth: 2)
                        .frame(width: 110, height: 110)
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.6)
                }

                Text("Подключение")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)

                Text(store.statusText.isEmpty ? "Подключаемся" : store.statusText)
                    .font(Theme.body)
                    .foregroundStyle(Theme.labelSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
                    .padding(.horizontal, Theme.gutter)

                Button("Отмена") { store.stopStream() }
                    .font(Theme.body)
                    .foregroundStyle(Theme.tint)
                    .padding(.top, 8)
            }
        }
    }
}

/// Экран стрима: видео на весь экран, поверх — панель «Информация о сети»
/// (концепт `StreamStatsFragment`) и меню сессии.
///
/// Плавающие кнопки меню — Liquid Glass (функциональные контролы поверх
/// медиа); контентный слой не трогаем.
struct StreamScreen: View {
    @EnvironmentObject private var store: SessionStore

    @State private var showMenu = false

    var body: some View {
        ZStack {
            VideoSurface(fill: store.videoFill) { view in
                store.attachVideoView(view)
            }
            .ignoresSafeArea()

            if store.metricsEnabled { metrics }

            if showMenu {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture { showMenu = false }

                menu
            }
        }
        .onChange(of: store.streamMenuOpen) { opened in
            showMenu = opened
        }
    }

    // MARK: - Метрики

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Информация о сети")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            row("PING", store.streamMetrics.ping > 0 ? "\(store.streamMetrics.ping) MS" : "—")
            row("FPS", "\(store.streamMetrics.fps)")
            row("Дропы кадров", "\(store.streamMetrics.frameDrops)")
            row("Разрешение",
                store.streamMetrics.resolution.isEmpty ? "—" : store.streamMetrics.resolution)
        }
        .font(.system(size: 13))
        .padding(20)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.top, 60)
        .padding(.leading, Theme.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Theme.labelSecondary)
                .frame(width: 120, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
    }

    // MARK: - Меню сессии

    private var menu: some View {
        VStack(spacing: 20) {
            Text("Сессия")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)

            VStack(spacing: 12) {
                menuButton(
                    store.metricsEnabled ? "Метрики на экране: вкл" : "Метрики на экране: выкл",
                    symbol: "chart.bar.fill"
                ) { store.toggleMetrics() }

                menuButton(
                    store.videoFill ? "Масштаб: весь экран" : "Масштаб: по рамке",
                    symbol: store.videoFill
                        ? "arrow.down.right.and.arrow.up.left"
                        : "arrow.up.left.and.arrow.down.right"
                ) { store.toggleVideoFill() }

                Button {
                    showMenu = false
                    store.stopStream()
                } label: {
                    Label("Выйти из сессии", systemImage: "power")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .prominentTint(Theme.iosRed)
            }
            .frame(width: 320)

            Text("Закрыть — кнопка «Назад» на пульте или тап по затемнению")
                .font(Theme.caption)
                .foregroundStyle(Theme.labelSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.gutter)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 32)
    }

    private func menuButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .glassOrBordered()
    }
}