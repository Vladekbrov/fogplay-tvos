import SwiftUI
import FogPlayCore

/// Вкладка «Компьютеры»: занятые (арендованные) компьютеры — активные
/// сессии, которые можно освободить, не начиная новую.
///
/// Строки — контент, поэтому `DS.cardBackground`, а не Liquid Glass
/// (`liquid-glass`: стекло не для списков). Действия — `ActionButton`.
///
/// «Обновить» — явная кнопка, а не `.refreshable`: на пульте нет жеста
/// «потянуть вниз» (анти-паттерн tvOS), поэтому список обновляется сам при
/// появлении экрана и по нажатию.
struct SessionsTabView: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.gridSpacing) {
                SectionHeader("Компьютеры",
                              subtitle: "Активные сессии. Освободив компьютер, вы завершите сессию — компьютер вернётся в список.",
                              action: ("Обновить", "arrow.clockwise", {
                                  controller.refreshActiveSessions()
                              }))

                if controller.activeSessions.isEmpty {
                    ScreenStateView(.empty("Нет занятых компьютеров. Когда сессия начнётся, компьютер появится здесь — и его можно будет освободить.")) {
                        controller.refreshActiveSessions()
                    }
                } else {
                    ForEach(controller.activeSessions) { session in
                        sessionRow(session)
                    }
                }
            }
            .padding(.horizontal, DS.safeInset)
            .padding(.vertical, DS.safeInset / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { controller.refreshActiveSessions() }
    }

    private func sessionRow(_ session: FogplaySession) -> some View {
        HStack(spacing: DS.gridSpacing) {
            VStack(alignment: .leading, spacing: 4) {
                Text(computerName(session))
                    .font(DS.cardTitle)
                Text("сессия \(session.hash.prefix(12))…")
                    .font(DS.secondary)
                    .foregroundStyle(DS.textSecondary)
                    .monosposedDigit()
            }

            Spacer(minLength: DS.gridSpacing)

            ActionButton("Освободить", symbol: "xmark.circle.fill", style: .destructive) {
                controller.finishActiveSession(hash: session.hash)
            }
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            DS.cardBackground,
            in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
        )
        .focusable(true)
    }

    private func computerName(_ session: FogplaySession) -> String {
        guard let name = session.computerName, !name.isEmpty else {
            return "Компьютер"
        }
        return name
    }
}