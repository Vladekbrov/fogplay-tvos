import SwiftUI
import FogPlayCore

/// Вкладка «Компьютеры»: занятые (арендованные) компьютеры — активные
/// сессии, которые можно отменить, не начиная новую.
struct SessionsTabView: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Занятые компьютеры")
                    .font(.largeTitle)
                    .bold()
                    .focusable(true)

                Text("Активные сессии. Можно освободить компьютер — сессия завершится, и компьютер вернётся в список.")
                    .foregroundStyle(.secondary)
                    .focusable(true)

                if controller.activeSessions.isEmpty {
                    Text("Нет арендованных компьютеров")
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 40)
                        .focusable(true)
                } else {
                    ForEach(controller.activeSessions) { session in
                        HStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(session.computerName ?? "компьютер")
                                    .font(.title3)
                                Text("сессия \(session.hash.prefix(12))…")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 20)
                            Button("Освободить", role: .destructive) {
                                controller.finishActiveSession(hash: session.hash)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .focusable(true)
                    }
                }
            }
            .padding(60)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { controller.refreshActiveSessions() }
    }
}