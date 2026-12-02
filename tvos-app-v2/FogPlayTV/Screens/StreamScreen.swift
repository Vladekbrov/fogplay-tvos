import SwiftUI
import FogPlayCore

/// Экран подключения — по образцу `PreloaderFragment`
/// (`fragment_preload.xml`) и `StreamPreloadFragment` обычной версии:
/// круги-фон, прелоадер, спиннер и статус («Подключение» + фаза).
///
/// В телефонной версии между выбором сервера и видео есть отдельная фаза —
/// её и показываем, вместо чёрного экрана.
struct ConnectingScreen: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        VStack(spacing: 28) {
            ZStack {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 240))
                    .foregroundStyle(Theme.accent.opacity(0.22))
                    .rotationEffect(.degrees(-12))
                    .focusable(true)
                Image(systemName: "circle.dashed")
                    .font(.system(size: 170))
                    .foregroundStyle(Theme.link.opacity(0.22))
                    .rotationEffect(.degrees(24))
                    .focusable(true)
                ProgressView()
                    .scaleEffect(2.4)
            }

            Text("Подключение")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            Text(store.statusText.isEmpty ? "Подключаемся" : store.statusText)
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

/// Экран стрима: видео на весь экран, поверх — метрики («Информация о
/// сети», как `StreamStatsFragment`) и меню сессии по кнопке «Назад».
///
/// Подсказка обычной версии: «Для настройки геймпада и качества
/// изображения нажмите кнопку OK на пульте».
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

    // MARK: - Метрики («Информация о сети»)

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Информация о сети")
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            row("PING", store.streamMetrics.ping > 0 ? "\(store.streamMetrics.ping) MS" : "—")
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
                .frame(width: 200, alignment: .leading)
            Text(value)
                .bold()
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
    }

    // MARK: - Меню сессии

    private var menu: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Text("Сессия")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .focusable(true)

                Text("Для настройки геймпада и качества изображения нажмите кнопку OK на пульте")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 640)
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