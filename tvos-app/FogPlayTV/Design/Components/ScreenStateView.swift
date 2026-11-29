import SwiftUI

/// Единое состояние экрана: загрузка / ошибка / пусто.
///
/// Заменяет три разных самопальных состояния по экранам (аудит, проблема P4):
/// одна композиция, одна типографика, одно поведение фокуса.
///
/// По `tvos-design`: заглушка обязана быть фокусируемой — иначе `ScrollView`
/// на tvOS не скроллится (REMOTE-01), а у состояния ошибки есть явное
/// действие «Повторить» (FOCUS-06: фокус по умолчанию на действии).
struct ScreenStateView: View {
    enum Kind {
        case loading
        case error(String)
        case empty(String)

        var title: String {
            switch self {
            case .loading: return "Загружаем…"
            case .error: return "Не получилось"
            case .empty(let text): return text
            }
        }

        var systemImage: String {
            switch self {
            case .loading: return "arrow.triangle.2.circlepath"
            case .error: return "exclamationmark.triangle.fill"
            case .empty: return "tray"
            }
        }

        var tint: Color {
            switch self {
            case .loading: return DS.textSecondary
            case .error: return DS.destructive
            case .empty: return DS.textSecondary
            }
        }
    }

    let kind: Kind
    /// Действие «Повторить» — только для ошибки.
    let retry: (() -> Void)?

    init(_ kind: Kind, retry: (() -> Void)? = nil) {
        self.kind = kind
        self.retry = retry
    }

    var body: some View {
        VStack(spacing: DS.sectionSpacing) {
            if case .loading = kind {
                ProgressView()
                    .scaleEffect(1.6, anchor: .center)
            } else {
                Image(systemName: kind.systemImage)
                    .font(DS.screenTitle)
                    .foregroundStyle(kind.tint)
            }

            Text(kind.title)
                .font(DS.body)
                .foregroundStyle(DS.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 720)

            if case .error(let message) = kind {
                Text(message)
                    .font(DS.secondary)
                    .foregroundStyle(DS.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 900)
            }

            if case .error = kind, let retry {
                ActionButton("Повторить", symbol: "arrow.clockwise", style: .prominent) {
                    retry()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable(true)
    }
}