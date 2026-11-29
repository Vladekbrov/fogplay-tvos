import SwiftUI
import FogPlayCore

/// Вкладка «Компьютеры»: занятые (арендованные) компьютеры — активные
/// сессии, которые можно освободить, не начиная новую.
///
/// Строки — контент, поэтому `DS.cardBackground`, а не Liquid Glass
/// (`liquid-glass`: стекло не для списков). «Освободить» — обычная кнопка:
/// на tvOS стекло и масштаб при фокусе даёт система, вручную их туда не
/// добавляем.
///
/// `.focusable(true)` на заголовках, текстах и строках оставлено намеренно:
/// без фокус-целей ScrollView на tvOS не скроллится (FOCUS-03/06).
///
/// «Обновить» — явная кнопка, а не `.refreshable`: на пульте нет жеста
/// «потянуть вниз» (анти-паттерн tvOS), поэтому список обновляется сам при
/// появлении экрана и по нажатию.
struct SessionsTabView: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.gridSpacing) {
                header

                Text("Активные сессии. Освободив компьютер, вы завершите сессию — компьютер вернётся в список.")
                    .font(DS.body)
                    .foregroundStyle(.secondary)
                    .focusable(true)

                if controller.activeSessions.isEmpty {
                    emptyState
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

    // MARK: - Заголовок и обновление

    private var header: some View {
        HStack(spacing: DS.gridSpacing) {
            Text("Компьютеры")
                .font(DS.screenTitle)
                .bold()
                .focusable(true)

            Spacer(minLength: DS.gridSpacing)

            Button {
                controller.refreshActiveSessions()
            } label: {
                Label("Обновить", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .font(DS.body)
            .disabled(controller.isBusy)
        }
    }

    // MARK: - Сессии

    private func sessionRow(_ session: FogplaySession) -> some View {
        HStack(spacing: DS.gridSpacing) {
            VStack(alignment: .leading, spacing: DS.gridSpacing / 2) {
                Text(computerName(session))
                    .font(DS.cardTitle)
                Text("сессия \(session.hash.prefix(12))…")
                    .font(DS.secondary)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer(minLength: DS.gridSpacing)

            Button("Освободить", role: .destructive) {
                controller.finishActiveSession(hash: session.hash)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .font(DS.body)
        }
        .padding(DS.gridSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            DS.cardBackground,
            in: RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
        )
        .focusable(true)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: DS.gridSpacing / 2) {
            Text("Нет занятых компьютеров")
                .font(DS.cardTitle)
            Text("Когда сессия начнётся, компьютер появится здесь — и его можно будет освободить.")
                .font(DS.secondary)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, DS.safeInset / 2)
        .focusable(true)
    }

    private func computerName(_ session: FogplaySession) -> String {
        guard let name = session.computerName, !name.isEmpty else {
            return "Компьютер"
        }
        return name
    }
}