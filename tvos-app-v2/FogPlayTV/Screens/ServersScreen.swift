import SwiftUI
import FogPlayCore

/// «Серверы» — вкладка сайта: все серверы без привязки к игре.
///
/// Показывает список компьютеров с процессором, видеокартой, пингом и
/// ценой; выбор сервера ведёт на экран игры-заглушки, т.к. без игры заказ
/// не создаётся.
struct ServersScreen: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    SectionHeader(
                        title: "Все серверы",
                        subtitle: "Выберите сервер — приложение подберёт игры, которые на нём можно запустить"
                    )

                    if store.servers.isEmpty {
                        ScreenState(kind: store.isBusy ? .loading : .empty("Серверы не найдены")) {
                            Task { await store.loadServers() }
                        }
                    } else {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            ForEach(store.servers) { server in
                                ServerRow(server: server) {}
                            }
                        }
                        .padding(.bottom, 140)
                    }
                }
                .padding(.horizontal, Theme.safeInset)
            }
            .navigationTitle("Серверы")
        }
        .task { await store.loadServers() }
    }
}

/// Строка сервера — как карточка на сайте: имя, теги, CPU/GPU, пинг, цена.
struct ServerRow: View {
    let server: FogplayComputer
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(server.name.uppercased())
                        .font(Theme.cardTitle)
                    HStack(spacing: 8) {
                        if server.needSteamAccount {
                            Badge(text: "Steam", tint: Theme.accent)
                        }
                        Badge(text: "Пинг \(server.bestPing.map { "\($0) мс" } ?? "—")",
                              tint: (server.bestPing ?? 0) > 100 ? Theme.warning : Theme.positive)
                    }
                    Text("CPU: \(server.cpu ?? "—")")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                    Text("GPU: \(server.gpu ?? "—")")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(server.displayPrice.map { String(format: "%.0f ₽/час", $0) } ?? "—")
                    .font(Theme.sectionTitle)
                    .bold()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        }
        .buttonStyle(.card)
        .accessibilityLabel("\(server.name), пинг \(server.bestPing.map { "\($0) мс" } ?? "неизвестен")")
    }
}