import SwiftUI
import FogPlayCore

/// Общие компоненты интерфейса — по образцу ОБЫЧНОЙ (телефонной) версии
/// клиента FogPlay. Каждый компонент повторяет структуру соответствующего
/// layout'а из `ClientFogplaySP.apk`:
/// - `TitleBar`      → fragment_title_view.xml (лого справа + заголовок caps)
/// - `GameCard`      → games_list_item.xml (обложка, цена над названием)
/// - `AutoPickCard`  → game_servers_item__autoservers_card.xml
/// - `ServerCard`    → game_servers_item__server.xml (теги, PING, GPU/CPU)
/// - `SteamControls` → game_servers_item__controls.xml
/// - `ProfileCell`   → ru.mts.design.cells.MTSCell (иконка, заголовок, субтитр)

// MARK: - Фокус

/// В обычной версии карточки не меняют заливку на фокусе — их выделяет
/// белая обводка (`drawable/bg_tv_focus.xml`). На tvOS это делает системный
/// стиль `.card` (приближение + тень), поэтому свои модификаторы не нужны.

// MARK: - Верхняя панель экрана

/// Заголовок экрана: название капсом + логотип справа (fragment_title_view).
struct TitleBar: View {
    let title: String

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Text(title)
                .font(Theme.cardTitle)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            LogoBadge()
        }
        .padding(.bottom, 12)
        .focusable(true)
    }
}

/// Логотип FogPlay (в APK — `@drawable/logo` 98×48dp).
struct LogoBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "gamecontroller.fill")
                .font(Theme.secondary)
            Text("FOG PLAY")
                .font(Theme.secondary)
                .fontWeight(.semibold)
        }
        .foregroundStyle(Theme.textPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.accent, in: Capsule())
        .accessibilityLabel("Fog Play")
    }
}

// MARK: - Карточка игры (games_list_item.xml)

struct GameCard: View {
    let game: FogplayGame
    var isPlayed: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                cover
                price
                Text(game.name)
                    .font(Theme.badge)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(height: 34, alignment: .topLeading)
            }
            .padding(6)
        }
        .buttonStyle(.card)
        .accessibilityLabel(game.name)
        .accessibilityHint(isPlayed ? "Уже играл" : "Открывает выбор сервера")
    }

    /// Обложка 95dp с центрированием (scaleType=centerInside), значок
    /// облачных сейвов слева сверху и замок для недоступных игр.
    private var cover: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if let url = coverURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        Theme.card
                    }
                } else {
                    Theme.card
                }
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)

            if game.savesOnline == "1" {
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(Theme.badge)
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(.ultraThinMaterial, in: Circle())
                    .padding(8)
            }

            if !isAvailable {
                Image(systemName: "lock.fill")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.67))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
    }

    /// «от N ₽/час» (game_price, 14sp) или «Доступно только на ПК».
    private var price: some View {
        Group {
            if isAvailable, let price = game.minPrice {
                Text("от \(formatted(price)) ₽/час")
                    .font(Theme.badge)
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
            } else {
                Text("Доступно только на ПК")
                    .font(Theme.badge)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var isAvailable: Bool { game.minPrice != nil }

    private func formatted(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.0f", value)
    }

    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }
}

// MARK: - Плитка автоподбора (card_computer_auto_phone.xml)

/// Карточка автоподбора из обычной версии: карточка 126dp на `@color/dark`
/// со скруглением 12dp, иконка сервера 60dp, название капсом (16sp),
/// описание (14sp) и цена (16sp, жирная, внизу).
struct AutoPickCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let price: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 16) {
                Image(systemName: symbol)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.link)
                    .frame(width: 60, height: 60)

                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(Theme.cardTitle)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(Theme.badge)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .frame(minHeight: 34, alignment: .topLeading)
                }

                Spacer(minLength: 20)

                if let price {
                    Text(price)
                        .font(Theme.cardTitle)
                        .bold()
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                } else {
                    Text("—")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 96)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        }
        .buttonStyle(.card)
        .disabled(price == nil)
        .accessibilityLabel(price == nil ? "\(title), нет в наличии" : "\(title), \(price ?? "")")
    }
}

// MARK: - Карточка сервера (computers_list_item.xml)

/// Карточка сервера из обычной версии: 256dp, `rounded_26dp_rectangle`
/// (@color/dark, радиус 26dp), иконка сервера + название (17sp), блок PING
/// справа, строки GPU/CPU (14sp), теги-чипы и цена (20sp) внизу.
struct ServerCard: View {
    let server: FogplayComputer
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: "desktopcomputer")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.link)
                        .frame(width: 40, height: 40)

                    Text(server.name)
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("PING")
                            .font(Theme.badge)
                            .fontWeight(.bold)
                            .foregroundStyle(Theme.label)
                        Text(server.bestPing.map { "\($0) мс" } ?? "—")
                            .font(Theme.secondary)
                            .fontWeight(.bold)
                            .foregroundStyle(pingColor)
                            .monospacedDigit()
                    }
                }

                HStack(spacing: 24) {
                    spec(title: "GPU:", value: server.gpu ?? "—")
                    spec(title: "CPU:", value: server.cpu ?? "—")
                }

                // Теги: Другие лаунчеры / Сейвы в облаке МТС / Требуется вход в Steam
                HStack(spacing: 8) {
                    Tag(text: "Другие лаунчеры", color: Theme.chipBlue)
                    Tag(text: "Сейвы в облаке МТС", color: Theme.chipGreen)
                    Tag(text: "Требуется вход в Steam", color: Theme.chipDark)
                }

                HStack(alignment: .bottom, spacing: 16) {
                    Text(server.displayPrice.map { String(format: "%.0f ₽/час", $0) } ?? "—")
                        .font(Theme.sectionTitle)
                        .fontWeight(.medium)
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                    Spacer(minLength: 16)
                    // Кнопка внутри кнопки не работает — это визуальная
                    // часть карточки, нажатие ловит вся карточка.
                    ConnectPill(title: "Подключиться")
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        }
        .buttonStyle(.card)
        .accessibilityLabel("\(server.name), пинг \(server.bestPing.map { "\($0) мс" } ?? "неизвестен")")
    }

    private func spec(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Theme.secondary)
                .foregroundStyle(Theme.label)
            Text(value)
                .font(Theme.secondary)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
        }
    }

    private var pingColor: Color {
        guard let ping = server.bestPing else { return Theme.textSecondary }
        if ping > 100 { return Theme.warning }
        return Theme.pingGood
    }
}

/// Тег-чип (rounded_12dp_rectangle с тонировкой).
struct Tag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(Theme.badge)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
}

// MARK: - Плашка

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(Theme.badge)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
}

// MARK: - Переключатель Steam + «Как играть в Steam?» (game_servers_item__controls.xml)

struct SteamControls: View {
    @Binding var isOn: Bool
    let helpAction: () -> Void

    var body: some View {
        HStack(spacing: 24) {
            // Тернарник в .buttonStyle(...) не компилируется (тип не
            // выводится) — ветви через Group.
            Group {
                if isOn {
                    Button {
                        isOn.toggle()
                    } label: { toggleLabel }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                } else {
                    Button {
                        isOn.toggle()
                    } label: { toggleLabel }
                        .buttonStyle(.bordered)
                }
            }
            .accessibilityValue(isOn ? "включено" : "выключено")

            Button("Как играть в Steam?", action: helpAction)
                .font(Theme.secondary)
                .buttonStyle(.bordered)
        }
    }

    private var toggleLabel: some View {
        HStack(spacing: 14) {
            Image(systemName: isOn ? "checkmark.square.fill" : "square")
                .font(Theme.sectionTitle)
            Text("Свой аккаунт Steam")
                .font(Theme.body)
        }
    }
}

// MARK: - Кнопка «Подключиться» (ru.mts.design.Button, акцент МТС #ff0032)

/// Настоящая кнопка: отдельным элементом, с фокусом.
struct ConnectButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.secondary)
                .fontWeight(.semibold)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.accent)
        .buttonBorderShape(.capsule)
    }
}

/// Ненажимаемая красная плашка — визуальная часть карточки сервера
/// (внутри `Button` вложенные кнопки не получают события).
struct ConnectPill: View {
    let title: String

    var body: some View {
        Text(title)
            .font(Theme.secondary)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Theme.accent, in: Capsule())
    }
}

// MARK: - Верхняя панель экрана серверов (phone_computers_activity.xml)

/// Панель как в `phone_computers_activity.xml`: кнопка «Назад» слева,
/// «Обновить» справа, крупный заголовок («Где играем?», 32sp) и подпись.
struct PhoneNavBar: View {
    let title: String
    var subtitle: String?
    let backAction: () -> Void
    let refreshAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Button {
                    backAction()
                } label: {
                    Image(systemName: "arrow.left")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Назад")

                Spacer(minLength: 16)

                Button {
                    refreshAction()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Обновить")
            }

            Text(title)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .focusable(true)

            if let subtitle {
                Text(subtitle)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .focusable(true)
            }
        }
    }
}

/// Переключаемые вкладки экрана серверов (`ru.mts.fogplay_tv.TabsView`):
/// «Автоподбор сервера» / «Все сервера» + кнопка «Фильтры».
struct PhoneTabs: View {
    let tabs: [String]
    @Binding var selected: Int
    let filterAction: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, title in
                // Тернарник в .buttonStyle(...) не компилируется (тип не
                // выводится) — ветви через Group.
                Group {
                    if selected == index {
                        Button {
                            selected = index
                        } label: { label(title) }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                    } else {
                        Button {
                            selected = index
                        } label: { label(title) }
                            .buttonStyle(.bordered)
                    }
                }
                .accessibilityLabel(title)
            }

            Button {
                filterAction()
            } label: {
                Image(systemName: "slider.horizontal")
                    .font(Theme.secondary)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Фильтры")
        }
    }

    private func label(_ title: String) -> some View {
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
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.badge)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .focusable(true)
    }
}

// MARK: - Ячейка профиля (MTSCell: иконка, заголовок, субтитр, шеврон)

struct ProfileCell: View {
    let symbol: String
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 20) {
                Image(systemName: symbol)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.link)
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(Theme.badge)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 16)
                Image(systemName: "chevron.right")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        }
        .buttonStyle(.card)
        .accessibilityLabel(title)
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
            case .error(let text): return text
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
                ConnectButton(title: "Повторить", action: retry)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable(true)
    }
}