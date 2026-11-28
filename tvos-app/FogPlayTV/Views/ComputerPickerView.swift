import SwiftUI
import FogPlayCore

/// Экран выбора компьютера — как на сайте: фильтры (облачные сейвы, свой
/// Steam-аккаунт), список компьютеров с ценой за час, CPU/GPU и бейджами,
/// а сверху — занятые компьютеры (активные сессии), которые можно
/// освободить, не начиная новую.
struct ComputerPickerView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    let game: FogplayGame

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if !controller.activeSessions.isEmpty {
                        activeSessionsSection
                    }
                    filtersSection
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
        }
        .onAppear { reload() }
    }

    private func reload() {
        controller.refreshActiveSessions()
        controller.loadComputers(gameId: game.id)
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
            filterRow(title: "Облачные сейвы", selection: controller.savesFilter) { filter in
                controller.setSavesFilter(filter)
                controller.loadComputers(gameId: game.id)
            }
            filterRow(title: "Свой Steam-аккаунт", selection: controller.steamFilter) { filter in
                controller.setSteamFilter(filter)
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
                Button(filter.label) { onPick(filter) }
                    .buttonStyle(selection == filter ? .borderedProminent : .bordered)
            }
        }
    }

    // MARK: - Компьютеры

    private var computersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Компьютеры: \(controller.computers.count)")
                .font(.headline)

            ForEach(controller.computers) { computer in
                Button {
                    controller.startStream(
                        game,
                        computer: computer,
                        steamAccount: controller.steamFilter == .yes
                    )
                    dismiss()
                } label: {
                    computerRow(computer)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func computerRow(_ computer: FogplayComputer) -> some View {
        HStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text(computer.name)
                    .font(.headline)
                Text(priceText(computer))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(computer.cpu ?? "?") · \(computer.gpu ?? "?")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 12) {
                    savesBadge(computer)
                    steamBadge(computer)
                }
            }
            Spacer(minLength: 16)
            Text("Играть")
                .font(.headline)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Цена за час: со скидкой, если она есть.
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