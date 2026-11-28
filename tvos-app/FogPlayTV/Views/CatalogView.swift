import SwiftUI
import FogPlayCore

/// Каталог игр (`GET /api/content/games/`).
struct CatalogView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var showJournal = false
    @State private var pickerGame: FogplayGame?
    @State private var showSessions = false
    @State private var showInfo = false

    private let columns = [
        GridItem(.adaptive(minimum: 300, maximum: 380), spacing: 32)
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
                                pickerGame = game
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
                    logo
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showSessions = true
                        controller.refreshActiveSessions()
                    } label: {
                        Image(systemName: "desktopcomputer")
                    }
                    Button {
                        showInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    Button("Журнал") { showJournal = true }
                    Button("Обновить") { controller.loadGames() }
                        .disabled(controller.isBusy)
                    if controller.isBusy {
                        ProgressView()
                    }
                    Button("Выйти") { controller.logout() }
                }
            }
            .overlay(alignment: .bottom) { logFooter }
            .onAppear {
                // Всегда спрашиваем API: после перезахода в приложение сессию нужно уметь занятый компьютер.
                controller.refreshActiveSessions()
            }
            .safeAreaInset(edge: .top) { errorBanner }
            // На tvOS нет классических поповеров — маленькое окно от значка
            // рисуем оверлеем вправо под панелью инструментов.
            .overlay {
                if showSessions || showInfo {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture {
                            showSessions = false
                            showInfo = false
                        }
                }
            }
            .overlay(alignment: .topTrailing) {
                if showSessions {
                    sessionsPopover
                        .padding(.top, 96)
                        .padding(.trailing, 48)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showInfo {
                    infoPopover
                        .padding(.top, 96)
                        .padding(.trailing, 48)
                }
            }
            .sheet(isPresented: $showJournal) {
                LogJournalView()
                    .environmentObject(controller)
            }
            .sheet(item: $pickerGame) { game in
                ComputerPickerView(game: game)
                    .environmentObject(controller)
            }
        }
    }

    /// Логотип слева — как на сайте. SVG нативно не
    /// рендерится, поэтому — текстовая версия той же марки.
    private var logo: some View {
        HStack(spacing: 10) {
            Image(systemName: "cloud.fill")
                .font(.title2)
            Text("FogPlay")
                .font(.title3)
                .bold()
        }
    }

    /// Маленькое окно от значка компьютера: занятые компьютеры
    /// и их освобождение (как на сайте).
    private var sessionsPopover: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Занятые компьютеры")
                .font(.headline)

            if controller.activeSessions.isEmpty {
                Text("Нет арендованных компьютеров")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(controller.activeSessions) { session in
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.computerName ?? "компьютер")
                                .font(.callout)
                            Text("сессия \(session.hash.prefix(10))…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        Button("Освободить", role: .destructive) {
                            controller.finishActiveSession(hash: session.hash)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            Button("Обновить") { controller.refreshActiveSessions() }
                .buttonStyle(.borderless)
        }
        .padding(32)
        .frame(width: 540)
    }

    private var infoPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FogPlay tvOS")
                .font(.headline)
            Text("Версия \(controller.appVersion) (сборка \(controller.appBuild))")
                .font(.caption)
            Text("Для диагностики — кнопка «Журнал».")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(width: 440)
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

/// Карточка игры как на сайте: обложка с значками
/// поверх картинки, ниже — название и цена. Нажатие
/// открывает карточку игры, а не сразу стрим.
private struct GameCard: View {
    let game: FogplayGame
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 10) {
                cover
                Text(game.name)
                    .font(.callout)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(priceLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
        }
        .buttonStyle(.card)
    }

    /// Цена с сайта: `min_price` — рублей за час.
    private var priceLabel: String {
        guard let price = game.minPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "от \(text) ₽/час"
    }

    private var cover: some View {
        ZStack(alignment: .topTrailing) {
            image
            badges
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var image: some View {
        if let url = game.images.first.flatMap({ URL(string: $0) }) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(Color.gray.opacity(0.25))
            Image(systemName: "photo")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
    }

    /// Значки поверх картинки, справа сверху — как на сайте.
    private var badges: some View {
        VStack(spacing: 6) {
            if savesSupported {
                savesBadge
            }
            if game.gamepad == "1" {
                gamepadBadge
            }
        }
        .padding(8)
    }

    private var savesSupported: Bool { game.savesOnline == "1" }

    private var savesBadge: some View {
        let supported = game.savesOnline == "1"
        return Image(systemName: supported ? "icloud.fill" : "icloud.slash")
            .font(.caption)
            .foregroundStyle(supported ? .green : .white.opacity(0.75))
            .padding(6)
            .background(.black.opacity(0.55), in: Circle())
    }

    private var gamepadBadge: some View {
        Image(systemName: "gamecontroller.fill")
            .font(.caption)
            .foregroundStyle(.white)
            .padding(6)
            .background(.black.opacity(0.55), in: Circle())
    }
}
