import SwiftUI
import FogPlayCore

/// Экран игры — по концепту GigaStudio (`game-detail.tsx`): обложка
/// 340px с градиентом, рейтинг/бейдж/цена, теги, переключатель
/// «Все серверы / Автоподбор», плитки топ-серверов, список серверов,
/// блок оплаты, «Об игре» и системные требования, а внизу — большое
/// действие «Играть от N ₽/час».
///
/// Плавающие кнопки «Назад»/«Закрыть»/«Избранное» — единственный
/// пользовательский Liquid Glass на экране (функциональные контролы
/// поверх медиа). Всё остальное — стандартные материалы.
struct GameDetailScreen: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    let game: FogplayGame

    @State private var mode: Mode = .all
    @State private var sort: Sort = .ping
    @State private var steamOn = false
    @State private var pendingStart: FogplayComputer?
    @State private var showSteamHelp = false

    private enum Mode: String, CaseIterable {
        case all = "Все серверы"
        case auto = "Автоподбор"
    }

    private enum Sort: String {
        case ping = "Пингу"
        case price = "Цене"
    }

    /// Плитки топ-серверов: лучшая цена / выбор геймеров / мощный.
    private var topServers: [(server: FogplayComputer, badge: String, note: String)] {
        guard let candidates = store.autoCandidates else { return [] }
        var result: [(server: FogplayComputer, badge: String, note: String)] = []
        if let first = candidates.minPrice.first, let server = server(for: first.computerId) {
            result.append((server, "Лучшая цена", "Сервер по минимальной цене за час"))
        }
        if let first = candidates.optimum.first, let server = server(for: first.computerId) {
            result.append((server, "Выбор геймеров", "Баланс между ценой и характеристиками"))
        }
        if let first = candidates.maxPower.first, let server = server(for: first.computerId) {
            result.append((server, "Мощный", "Максимальная производительность"))
        }
        return result
    }

    private func server(for id: Int) -> FogplayComputer? {
        store.servers.first { $0.id == id }
    }

    private var sortedServers: [FogplayComputer] {
        let list = store.servers
        return sort == .ping
            ? list.sorted { ($0.bestPing ?? .max) < ($1.bestPing ?? .max) }
            : list.sorted { ($0.displayPrice ?? .infinity) < ($1.displayPrice ?? .infinity) }
    }

    private var priceFrom: Double { game.minPrice ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                cover
                info
            }
            .padding(.bottom, 48)
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(AppBackground())
        .overlay(alignment: .topLeading) {
            FloatingGlassButton(symbol: "chevron.left", accessibilityLabel: "Назад") {
                dismiss()
            }
            .padding(.leading, Theme.gutter)
            .padding(.top, 56)
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 10) {
                FloatingGlassButton(symbol: "heart", accessibilityLabel: "В избранное") {}
                FloatingGlassButton(symbol: "xmark", accessibilityLabel: "Закрыть") {
                    dismiss()
                }
            }
            .padding(.trailing, Theme.gutter)
            .padding(.top, 56)
        }
        .alert("Пинг выше 100 мс", isPresented: Binding(
            get: { pendingStart != nil },
            set: { if !$0 { pendingStart = nil } }
        )) {
            Button("Отмена", role: .cancel) { pendingStart = nil }
            Button("Продолжить") { confirmStart() }
        } message: {
            Text("Пинг \(pendingStart?.bestPing ?? 0) мс — управление может быть с задержкой. Рекомендуем серверы с пингом до 100 мс.")
        }
        .alert("Как играть в Steam?", isPresented: $showSteamHelp) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Для игр, которым нужен Steam, войдите в свой аккаунт Steam на сервере перед запуском. Если своего аккаунта нет — включите «Свой аккаунт Steam», и приложение подберёт сервер, где вход уже выполнен.")
        }
        .task { await store.loadGameData(gameId: game.id) }
    }

    // MARK: - Обложка

    private var cover: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let url = coverURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Theme.fill2
                    }
                } else {
                    Theme.fill2
                }
            }

            LinearGradient(
                colors: [Color.black, Color.black.opacity(0.30), Color.black.opacity(0.40)],
                startPoint: .bottom,
                endPoint: .top
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let score = game.metacriticScore {
                        chip(symbol: "star.fill", text: "\(score / 10).\(score % 10)",
                             background: Theme.fill3, foreground: .white)
                    }
                    chip(symbol: nil, text: priceText, background: Theme.tint, foreground: .white)
                }
                Text(game.name)
                    .font(.system(size: 28, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(gameMeta)
                    .font(Theme.body)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 16)
        }
        .frame(height: 340)
        .clipped()
    }

    private func chip(symbol: String?, text: String, background: Color, foreground: Color) -> some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.iosYellow)
            }
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(foreground)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(background, in: Capsule())
    }

    private var priceText: String {
        PriceFormat.from(game.minPrice)
    }

    private var gameMeta: String {
        var parts: [String] = []
        if game.savesOnline == "1" { parts.append("Сейвы в облаке") }
        if game.gamepad == "1" { parts.append("Геймпад") }
        return parts.isEmpty ? "FogPlay" : parts.joined(separator: " · ")
    }

    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }

    // MARK: - Контент под обложкой

    private var info: some View {
        VStack(alignment: .leading, spacing: 20) {
            SteamControls(isOn: $steamOn) {
                showSteamHelp = true
            }
            .padding(.horizontal, Theme.gutter)

            modePicker

            if mode == .all {
                topServersRow
                serversHeader
                serversList
                pingHint
            } else {
                autoPickCard
            }

            promoCard
            aboutCard
            cta
        }
        .padding(.top, 20)
    }

    private var modePicker: some View {
        Segmented(
            value: mode,
            options: [(.all, Mode.all.rawValue), (.auto, Mode.auto.rawValue)]
        ) { next in
            mode = next
        }
        .padding(.horizontal, Theme.gutter)
    }

    // MARK: - Топ-серверы

    private var topServersRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(topServers.enumerated()), id: \.offset) { _, item in
                    TopServerCard(server: item.server, badge: item.badge, note: item.note) {
                        start(item.server)
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
        }
        .padding(.top, 16)
    }

    // MARK: - Список серверов

    private var serversHeader: some View {
        HStack {
            Text("Серверы (\(sortedServers.count))")
                .font(Theme.sectionTitle)
                .foregroundStyle(.white)
            Spacer(minLength: 12)
            Segmented(
                value: sort,
                options: [(.ping, Sort.ping.rawValue), (.price, Sort.price.rawValue)]
            ) { next in
                sort = next
            }
            .frame(width: 160)
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 24)
    }

    @ViewBuilder
    private var serversList: some View {
        if store.servers.isEmpty {
            (store.isBusy ? AnyView(LoadingState()) : AnyView(EmptyState(text: "Серверы не найдены")))
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 24)
        } else {
            GroupedList {
                ForEach(Array(sortedServers.enumerated()), id: \.element.id) { index, server in
                    ServerRow(server: server) { start(server) }
                    if index < sortedServers.count - 1 {
                        Divider().background(Theme.separator)
                    }
                }
            }
            .padding(.top, 12)
        }
    }

    private var pingHint: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "gauge")
                .font(.system(size: 13))
                .foregroundStyle(Theme.labelTertiary)
            Text("Рекомендуем выбирать серверы с пингом до 100 мс — иначе управление в игре может идти с задержкой.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.labelTertiary)
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 12)
    }

    // MARK: - Автоподбор

    @ViewBuilder
    private var autoPickCard: some View {
        if let server = store.servers.first {
            VStack(alignment: .leading, spacing: 12) {
                Text("Автоподбор сервера")
                    .font(Theme.bodyMedium)
                    .foregroundStyle(Theme.tint)
                Text("Лучший баланс мощности и пинга")
                    .font(Theme.bodyLarge)
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 6) {
                    SpecRow(symbol: "cpu", label: "CPU", value: server.cpu ?? "—")
                    SpecRow(symbol: "memorychip", label: "GPU", value: server.gpu ?? "—")
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "wifi")
                                .font(.system(size: 13))
                            Text("\(server.bestPing ?? 0) мс")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundStyle(pingColor(server.bestPing))
                        HStack(spacing: 4) {
                            Text(price)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)
                            Text("₽/час")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.6))
                        }
                    }
                    Spacer(minLength: 12)
                    TintButton(title: "Начать игру") { start(server) }
                }
            }
            .padding(20)
            .background(
                LinearGradient(
                    colors: [Theme.tint.opacity(0.25), Theme.fill2],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 16)
        } else if store.isBusy {
            LoadingState()
                .padding(.top, 24)
        }
    }

    private var price: String {
        game.minPrice.map { PriceFormat.perHour($0) } ?? "—"
    }

    private func pingColor(_ ping: Int?) -> Color {
        guard let ping else { return Theme.labelSecondary }
        if ping < 20 { return Theme.iosGreen }
        if ping < 30 { return Theme.iosYellow }
        return Theme.iosOrange
    }

    // MARK: - Плашка оплаты

    private var promoCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "ticket")
                .font(.system(size: 20))
                .foregroundStyle(Theme.tint)
                .frame(width: 40, height: 40)
                .background(Theme.tint.opacity(0.20), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Бесплатный час по коду")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Для новых игроков, с 02:00 до 12:00")
                    .font(Theme.bodyMedium)
                    .foregroundStyle(Theme.labelSecondary)
            }
            Spacer(minLength: 8)
            Text("FAQ-SECRET-HOUR")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.85))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.fill3, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(16)
        .background(Theme.fill2, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 24)
    }

    // MARK: - Об игре

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Об игре")
                .font(Theme.sectionTitle)
                .foregroundStyle(.white)

            if let description = game.description, !description.isEmpty {
                Text(description)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.white.opacity(0.75))
            }

            if game.savesOnline == "1" {
                GroupedList {
                    SettingsRow(symbol: "icloud.and.arrow.up", label: "Сейвы в облаке МТС",
                                value: "Поддерживается") {}
                }
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 32)
    }

    // MARK: - Главное действие

    private var cta: some View {
        HStack(spacing: 12) {
            Button {
                start(sortedServers.first)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Играть от \(priceText)")
                        .font(.system(size: 17, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .prominentTint(Theme.tint)
            .disabled(sortedServers.isEmpty)

            FloatingGlassButton(symbol: "heart", accessibilityLabel: "В избранное") {}
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 28)
    }

    // MARK: - Действия

    private func start(_ server: FogplayComputer?) {
        guard let server else { return }
        if let ping = server.bestPing, ping > 100 {
            pendingStart = server
        } else {
            store.startStream(game, computer: server, steamAccount: steamOn)
        }
    }

    private func confirmStart() {
        if let server = pendingStart {
            store.startStream(game, computer: server, steamAccount: steamOn)
        }
        pendingStart = nil
    }
}