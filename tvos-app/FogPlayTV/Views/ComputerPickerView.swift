import SwiftUI
import FogPlayCore

/// Экран перед запуском игры — как на сайте: три плитки быстрого выбора
/// (лучшая цена / выбор геймеров / мощный), фильтры, список серверов с
/// пингом и подтверждение брони с предупреждением о пинге выше 100 мс.
struct ComputerPickerView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    let game: FogplayGame

    /// Компьютер, выбранный с высоким пингом — ждёт подтверждения.
    @State private var pendingStart: FogplayComputer?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    autoTiersSection
                    if !controller.activeSessions.isEmpty {
                        activeSessionsSection
                    }
                    filtersSection
                    descriptionSection
                    computersSection
                }
                .padding(48)
            }
            .navigationTitle("Компьютер для «\(game.name)»")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if controller.isBusy {
                        ProgressView()
                    }
                    Button("Обновить") { reload() }
                }
            }
            .alert("Пинг выше 100 мс", isPresented: Binding(
                get: { pendingStart != nil },
                set: { if !$0 { pendingStart = nil } }
            )) {
                Button("Отмена", role: .cancel) { pendingStart = nil }
                Button("Продолжить") {
                    if let computer = pendingStart {
                        startComputer(computer)
                    }
                    pendingStart = nil
                }
            } message: {
                Text("Пинг \(pendingStart?.bestPing ?? 0) мс — управление в игре может быть с задержкой. Рекомендуем серверы с пингом до 100 мс.")
            }
        }
        .onAppear { reload() }
    }

    private func reload() {
        controller.refreshActiveSessions()
        controller.loadAutoCandidates(gameId: game.id)
        controller.loadComputers(gameId: game.id)
    }

    private func startComputer(_ computer: FogplayComputer) {
        controller.startStream(
            game,
            computer: computer,
            steamAccount: controller.steamFilter == .yes
        )
        dismiss()
    }

    /// Пинг выше 100 мс — сначала предупреждение, как на сайте.
    private func confirmOrStart(_ computer: FogplayComputer) {
        if let ping = computer.bestPing, ping > 100 {
            pendingStart = computer
        } else {
            startComputer(computer)
        }
    }

    // MARK: - Три плитки (как на сайте)

    private var autoTiersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Быстрый выбор")
                .font(.headline)

            HStack(spacing: 24) {
                tierCard(
                    title: "Лучшая цена",
                    subtitle: "Сервер по минимальной цене за час",
                    symbol: "tag.fill",
                    candidate: controller.autoCandidates?.minPrice.first
                )
                tierCard(
                    title: "Выбор геймеров",
                    subtitle: "На этом сервере играют чаще",
                    symbol: "person.3.fill",
                    candidate: controller.autoCandidates?.optimum.first
                )
                tierCard(
                    title: "Мощный",
                    subtitle: "Лучшие характеристики для всех игр",
                    symbol: "cpu",
                    candidate: controller.autoCandidates?.maxPower.first
                )
            }
        }
    }

    private func tierCard(title: String, subtitle: String, symbol: String,
                          candidate: AutoCandidate?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(height: 34, alignment: .topLeading)

            if let candidate = candidate {
                Text("\(candidate.price ?? "?") ₽/час")
                    .font(.title3)
                    .bold()
                Button("Начать игру") {
                    controller.startStream(game, auto: candidate,
                                           steamAccount: controller.steamFilter == .yes)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            } else {
                Text("нет в наличии")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: - Занятые компьютеры

    private var activeSessionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Занятые компьютеры — активные сессии")
                .font(.headline)
            Text("Можно освободить, не начиная новую: завершение сессии вернёт компьютер в список.")
                .font(.caption)
                .foregroundStyle(.secondary)

            ForEach(controller.activeSessions) { session in
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.computerName ?? "компьютер")
                            .font(.headline)
                        Text("сессия \(session.hash.prefix(10))…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 16)
                    Button("Освободить", role: .destructive) {
                        controller.finishActiveSession(hash: session.hash)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(18)
                .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    // MARK: - Фильтры

    private var filtersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Фильтр сейвов — только если игра их вообще поддерживает (как на сайте).
            if game.savesOnline == "1" {
                filterRow(title: "Поддержка сейвов", selection: controller.savesFilter) { filter in
                    controller.setSavesFilter(filter)
                    controller.loadComputers(gameId: game.id)
                }
            }
            filterRow(title: "Свой аккаунт Steam", selection: controller.steamFilter) { filter in
                controller.setSteamFilter(filter)
                controller.loadComputers(gameId: game.id)
                controller.loadAutoCandidates(gameId: game.id)
            }
            filterRow(title: "Нужен Steam", selection: controller.steamGameFilter) { filter in
                controller.setSteamGameFilter(filter)
                controller.loadComputers(gameId: game.id)
            }
        }
    }

    private func filterRow(title: String,
                           selection: SessionController.ComputerFilter,
                           onPick: @escaping (SessionController.ComputerFilter) -> Void) -> some View {
        HStack(spacing: 20) {
            Text(title)
                .frame(width: 280, alignment: .leading)
            ForEach(SessionController.ComputerFilter.allCases, id: \.self) { filter in
                if selection == filter {
                    Button(filter.label) { onPick(filter) }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button(filter.label) { onPick(filter) }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - Список серверов

    private var computersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Серверы: \(controller.computers.count)")
                .font(.headline)

            ForEach(controller.computers) { computer in
                Button {
                    confirmOrStart(computer)
                } label: {
                    computerRow(computer)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Описание игры — ниже фильтров, как на сайте.
    private var descriptionSection: some View {
        Group {
            if let description = game.description, !description.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Описание")
                        .font(.headline)
                    Text(description)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func computerRow(_ computer: FogplayComputer) -> some View {
        HStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Сервер: \(computer.name)")
                    .font(.headline)

                HStack(spacing: 12) {
                    if let ping = computer.bestPing {
                        Label("\(ping) мс", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.caption)
                            .foregroundStyle(ping > 100 ? .orange : .green)
                    }
                    steamBadge(computer)
                    savesBadge(computer)
                }

                Text("\(computer.cpu ?? "?") · \(computer.gpu ?? "?")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 8) {
                Text(priceText(computer))
                    .font(.headline)
                Text("Играть")
                    .font(.caption)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(.blue, in: Capsule())
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func priceText(_ computer: FogplayComputer) -> String {
        guard let price = computer.displayPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "\(text) ₽/час"
    }

    private func savesBadge(_ computer: FogplayComputer) -> some View {
        let supported = computer.supportsSaves(gameId: game.id)
        return Label(
            supported ? "Сейвы: есть" : "Сейвов нет",
            systemImage: supported ? "icloud.fill" : "icloud.slash"
        )
        .font(.caption)
        .foregroundStyle(supported ? .green : .secondary)
    }

    private func steamBadge(_ computer: FogplayComputer) -> some View {
        Label(
            computer.needSteamAccount ? "Нужен свой Steam" : "Steam не нужен",
            systemImage: computer.needSteamAccount ? "person.crop.circle.badge.questionmark" : "checkmark.circle"
        )
        .font(.caption)
        .foregroundStyle(computer.needSteamAccount ? .orange : .secondary)
    }
}