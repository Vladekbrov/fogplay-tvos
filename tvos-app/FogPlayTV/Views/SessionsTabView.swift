import SwiftUI
import FogPlayCore

/// Вкладка «Компьютеры»: занятые (арендованные) компьютеры — активные
/// сессии, которые можно отменить, не начиная новую.
///
/// Строки — контент, поэтому материалы, не Liquid Glass (`liquid-glass`:
/// стекло не для списков). «Освободить» — функциональная кнопка: стекло
/// даёт система при фокусе, вручную его не добавляем.
///
/// `.focusable(true)` на заголовках, текстах и строках оставлен намеренно:
/// без фокус-целей ScrollView на tvOS не скроллится (FOCUS-03/06).
struct SessionsTabView: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Design.gridSpacing) {
                Text("Занятые компьютеры")
                    .font(Design.screenTitle)
                    .bold()
                    .focusable(true)

                Text("Активные сессии. Можно освободить компьютер — сессия завершится, и компьютер вернётся в список.")
                    .font(Design.body)
                    .foregroundStyle(.secondary)
                    .focusable(true)

                if controller.activeSessions.isEmpty {
                    Text("Нет арендованных компьютеров")
                        .font(Design.body)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 40)
                        .focusable(true)
                } else {
                    ForEach(controller.activeSessions) { session in
                        HStack(spacing: Design.gridSpacing) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(session.computerName ?? "компьютер")
                                    .font(Design.body)
                                Text("сессия \(session.hash.prefix(12))…")
                                    .font(Design.secondary)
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
                        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: Design.radiusCard, style: .continuous))
                        .focusable(true)
                    }
                }
            }
            .padding(Design.safeInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { controller.refreshActiveSessions() }
    }
}