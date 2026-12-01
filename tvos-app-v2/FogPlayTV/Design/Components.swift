import SwiftUI
import FogPlayCore

/// Общие компоненты интерфейса — по мотивам сайта fogplay.mts.ru.
///
/// Карточка игры как на сайте: обложка, значок облачных сейвов в углу,
/// название, цена «от N ₽/час». Жанровые чипы и переключатели — как
/// фильтры сайта.

// MARK: - Карточка игры

struct GameCard: View {
    let game: FogplayGame
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                cover
                Text(game.name)
                    .font(Theme.cardTitle)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(height: 64, alignment: .topLeading)
                HStack(spacing: 8) {
                    if game.savesOnline == "1" {
                        Image(systemName: "icloud.and.arrow.up")
                            .font(Theme.badge)
                            .foregroundStyle(Theme.accent)
                    }
                    Text(priceText)
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .monospacedDigit()
                }
            }
            .padding(8)
        }
        .buttonStyle(.card)
        .accessibilityLabel(game.name)
        .accessibilityHint("Открывает выбор сервера")
    }

    private var priceText: String {
        guard let price = game.minPrice else { return "Цена по тарифу" }
        let amount = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "от \(amount) ₽/час"
    }

    private var cover: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let url = coverURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Theme.card
                    }
                } else {
                    Theme.card
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if game.savesOnline == "1" {
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(Theme.badge)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .padding(10)
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
    }

    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }
}

// MARK: - Жанровой чип (как на сайте)

struct GenreChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        // Тернарник в .buttonStyle(...) не компилируется (тип не выводится),
        // поэтому ветви через Group. Выбор виден и по стилю, и по цвету.
        Group {
            if isSelected {
                Button(action: action) { label }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            } else {
                Button(action: action) { label }
                    .buttonStyle(.bordered)
            }
        }
        .accessibilityLabel(title)
    }

    private var label: some View {
        Text(title)
            .font(Theme.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
    }
}

// MARK: - Секция

struct SectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.sectionTitle)
                .fontWeight(.semibold)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .focusable(true)
    }
}

// MARK: - Плашка

struct Badge: View {
    let text: String
    var tint: Color = Theme.textSecondary

    var body: some View {
        Text(text)
            .font(Theme.badge)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint.opacity(0.28), in: Capsule())
    }
}

// MARK: - Состояние экрана (загрузка / ошибка / пусто)

struct ScreenState: View {
    enum Kind: Equatable {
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
    }

    let kind: Kind
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 20) {
            if case .loading = kind {
                ProgressView().scaleEffect(1.6)
            } else {
                Image(systemName: kind == .error("") ? "exclamationmark.triangle.fill" : "tray")
                    .font(Theme.screenTitle)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(kind.title)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 720)
            if case .error = kind, let retry {
                Button("Повторить", action: retry)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable(true)
    }
}

// MARK: - Кнопка подключения (зелёная, как на сайте)

struct ConnectButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "play.fill")
                Text(title)
            }
            .font(Theme.body)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.positive)
    }
}