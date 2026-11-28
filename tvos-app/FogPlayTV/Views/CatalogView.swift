import SwiftUI
import FogPlayCore

/// Каталог игр (`GET /api/content/games/`).
struct CatalogView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false

    private let columns = [
        GridItem(.adaptive(minimum: 560, maximum: 900), spacing: 48)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                if controller.games.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: 48) {
                        ForEach(controller.games, id: \.id) { game in
                            GameCard(game: game) {
                                controller.startStream(game)
                            }
                        }
                    }
                    .padding(.horizontal, 60)
                    .padding(.vertical, 40)
                }
            }
            .navigationTitle("Каталог")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Обновить") { controller.loadGames() }
                        .disabled(controller.isBusy)
                    Button("Журнал") { showJournal = true }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if controller.isBusy {
                        ProgressView()
                    }
                    Button("Выйти") { controller.logout() }
                }
            }
            .overlay(alignment: .bottom) { logFooter }
            .safeAreaInset(edge: .top) { errorBanner }
            .sheet(isPresented: $showJournal) {
                LogJournalView()
                    .environmentObject(controller)
            }
        }
    }

    /// Сообщение об ошибке: раньше `errorText` показывался только в пустом
    /// каталоге, и ошибка подключения («деньги списаны, стрима нет») была
    /// невидима, пока игры загружены.
    @ViewBuilder
    private var errorBanner: some View {
        if let error = controller.errorText, !error.isEmpty {
            HStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                Text(error)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .lineLimit(3)
                Spacer(minLength: 12)
                Button("Скрыть") { controller.clearError() }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThickMaterial)
        }
    }

    /// Адрес журнала для браузера — чтобы пользователь мог открыть лог
    /// и диагностировать сбой (деньги списаны, а стрима нет) без Xcode.
    @ViewBuilder
    private var logFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FogPlayTV v\(controller.appVersion) (сборка \(controller.appBuild))")
            if let url = controller.logURL {
                Text("Журнал: \(url)")
            } else {
                Text("Журнал: сервер не поднялся — нажмите «Журнал» для диагностики")
                    .foregroundStyle(.red)
            }
            Text("Сервер: \(controller.logServerStatus)")
                .foregroundStyle(controller.logServerStatus.hasPrefix("✓") ? .green : .secondary)
        }
        .font(.caption.monospaced())
        .foregroundStyle(.secondary)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThickMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 72))
                .foregroundStyle(.secondary)
            Text(controller.statusText.isEmpty ? "Каталог загружается…" : controller.statusText)
                .font(.title3)
                .foregroundStyle(.secondary)
            if let error = controller.errorText {
                Text(error).font(.callout).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(120)
    }
}

/// Карточка игры как на сайте: слева название, ниже цена
/// «от N ₽/час», рядом — поддержка облачных сейвов; справа обложка.
private struct GameCard: View {
    let game: FogplayGame
    let play: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text(game.name)
                    .font(.title3)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(priceLabel)
                    .font(.headline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    savesBadge
                    if game.gamepad == "1" {
                        gamepadBadge
                    }
                }

                Button("Играть", action: play)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            }

            Spacer(minLength: 16)

            cover
        }
        .padding(20)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    /// Цена с сайта: `min_price` — рублей за час.
    private var priceLabel: String {
        guard let price = game.minPrice else { return "цена на сайте" }
        return "от \(Self.priceText(price)) ₽/час"
    }

    private static func priceText(_ value: Double) -> String {
        if value == value.rounded(), value < 1_000_000 { return String(Int(value)) }
        return String(format: "%.0f", value)
    }

    private var savesSupported: Bool { game.savesOnline == "1" }

    private var savesBadge: some View {
        Label(
            savesSupported ? "Облачные сейвы: есть" : "Облачных сейвов нет",
            systemImage: savesSupported ? "icloud.fill" : "icloud.slash"
        )
        .font(.caption)
        .foregroundStyle(savesSupported ? .green : .secondary)
    }

    private var gamepadBadge: some View {
        Label("Геймпад", systemImage: "gamecontroller.fill")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var cover: some View {
        if let url = game.images.first.flatMap({ URL(string: $0) }) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    placeholder
                }
            }
            .frame(width: 300, height: 180)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            placeholder
                .frame(width: 300, height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(Color.gray.opacity(0.25))
            Image(systemName: "photo")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        }
    }
}
