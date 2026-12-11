import SwiftUI
import FogPlayCore

/// Компоненты интерфейса iOS-приложения — по концепту GigaStudio
/// (`components/fogplay/*`): карточки игр, «Продолжить», чипы, сегменты,
/// карточки серверов, списки настроек.
///
/// Каждый компонент повторяет размеры и цвета концепта (Tailwind-классы
/// перенесены в точки и цвета Theme).

// MARK: - Заголовок секции

/// `SectionHeader` концепта: заголовок 20px bold + необязательная ссылка
/// tint 15px с шевроном.
struct SectionHeader: View {
    let title: String
    var action: String?
    var onAction: () -> Void = {}

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.sectionTitle)
                .foregroundStyle(.white)
            Spacer(minLength: 12)
            if let action {
                Button(action: onAction) {
                    HStack(spacing: 2) {
                        Text(action)
                            .font(Theme.body)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Theme.tint)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 12)
    }
}

// MARK: - Карточка игры (game-card.tsx)

/// `GameCard` концепта: обложка с градиентом снизу, значок «Новое»
/// (ios-red) слева сверху, бейдж (белый/чёрный) справа сверху, название
/// 13px semibold и строка «рейтинг · от N ₽/час» 11px.
struct GameCard: View {
    let game: FogplayGame
    var showsNewBadge = false
    var badge: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                cover

                LinearGradient(
                    colors: [Color.black.opacity(0.85), Color.black.opacity(0.10), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )

                VStack(alignment: .leading, spacing: 0) {
                    if showsNewBadge {
                        Text("Новое")
                            .font(.system(size: 10, weight: .semibold))
                            .textCase(.uppercase)
                            .tracking(0.5)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Theme.iosRed, in: Capsule())
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                if let badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.9), in: Capsule())
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(game.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    meta
                }
                .padding(10)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(game.name)
    }

    /// «★ рейтинг · от N ₽/час» — рейтинг показываем, когда API его отдаёт.
    @ViewBuilder
    private var meta: some View {
        HStack(spacing: 4) {
            Image(systemName: "star.fill")
                .font(.system(size: 9))
                .foregroundStyle(Theme.iosYellow)
            if let score = game.metacriticScore {
                Text("\(score / 10).\(score % 10)")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.7))
                Text("·")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.4))
            }
            Text(priceText)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.tint)
        }
    }

    private var priceText: String {
        guard let price = game.minPrice else { return "по тарифу" }
        return PriceFormat.from(price)
    }

    private var cover: some View {
        Group {
            if let url = coverURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.fill2
                }
            } else {
                Theme.fill2
            }
        }
    }

    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }
}

// MARK: - Карточка «Продолжить» (ContinueCard)

/// `ContinueCard` концепта: обложка 160×256, градиент, название 15px
/// semibold и полоса прогресса с процентом.
struct ContinueCard: View {
    let game: FogplayGame
    var progress: Double?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Group {
                    if let url = coverURL {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Theme.fill2
                        }
                    } else {
                        Theme.fill2
                    }
                }

                LinearGradient(
                    colors: [Color.black.opacity(0.90), Color.black.opacity(0.25), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text(game.name)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    if let progress {
                        HStack(spacing: 8) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.25))
                                    Capsule().fill(.white)
                                        .frame(width: geo.size.width * progress)
                                }
                            }
                            .frame(height: 4)
                            Text("\(Int(progress * 100))%")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.7))
                                .monospacedDigit()
                        }
                    }
                }
                .padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(game.name)
    }

    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: URL(string: "https://fogplay.mts.ru"))
    }
}

// MARK: - Чип категории (catalog-screen.tsx)

/// Чип фильтра каталога: активный — заливка tint, иной — fills-3.
struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? .white : Color.white.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Theme.tint : Theme.fill3, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

// MARK: - Сегментированный переключатель (Segmented)

/// `Segmented` концепта: подложка fills-2, активный сегмент fills-3.
struct Segmented<T: Hashable>: View {
    let value: T
    let options: [(value: T, label: String)]
    let onChange: (T) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<options.count, id: \.self) { index in
                Button {
                    onChange(options[index].value)
                } label: {
                    Text(options[index].label)
                        .font(.system(size: 13, weight: value == options[index].value ? .semibold : .medium))
                        .foregroundStyle(value == options[index].value ? .white : Theme.labelSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(value == options[index].value ? Theme.fill3 : .clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Theme.fill2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Кнопка действия

/// Основное действие концепта: на iOS 26 — `.glassProminent` с тонировкой
/// (Liquid Glass для primary action), на старых системах — пилюля tint.
struct TintButton: View {
    let title: String
    var symbol: String = "play.fill"
    var isProminent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: isProminent ? 16 : 13, weight: .semibold))
                Text(title)
                    .font(.system(size: isProminent ? 17 : 15, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, isProminent ? 24 : 16)
            .padding(.vertical, isProminent ? 12 : 10)
        }
        .prominentTint(Theme.tint)
    }
}

/// Плавающая кнопка поверх медиа (назад/закрыть/избранное на экране игры):
/// размытая подложка-круг — единственное место, где «стекло» уместно
/// (функциональный контрол поверх контента).
struct FloatingGlassButton: View {
    let symbol: String
    var accessibilityLabel: String
    var tint: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint ?? .white)
                .frame(width: 40, height: 40)
        }
        .glassBackground(corner: 20, shape: .circle)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Белая кнопка поверх градиентной плашки (как «Выбрать игру»).
struct WhiteButton: View {
    let title: String
    var symbol: String = "play.fill"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(Theme.tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(.white, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Строка характеристики сервера (SpecRow)

/// `SpecRow` концепта: иконка, подпись (label-secondary), значение.
struct SpecRow: View {
    let symbol: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(Theme.labelSecondary)
                .frame(width: 14)
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(Theme.labelSecondary)
                .frame(width: 28, alignment: .leading)
            Text(value)
                .font(.system(size: 13))
                .foregroundStyle(Color.white.opacity(0.85))
                .lineLimit(1)
        }
    }
}

// MARK: - Чипы сервера (ServerChips)

/// `ServerChips` концепта: «Steam» и «Сейвы в облаке МТС» на fills-3.
struct ServerChips: View {
    let server: FogplayComputer

    var body: some View {
        HStack(spacing: 6) {
            if server.needSteamAccount {
                chip(symbol: "gamecontroller", text: "Steam")
            }
            chip(symbol: "icloud.and.arrow.up", text: "Сейвы в облаке МТС")
        }
    }

    private func chip(symbol: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 10))
                .foregroundStyle(Theme.tint)
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.75))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(Theme.fill3, in: Capsule())
    }
}

// MARK: - Плитка топ-сервера (TopServerCard)

/// `TopServerCard` концепта: стекло soft, бейдж варианта (зелёный / tint /
/// фиолетовый), цена 26px, характеристики, чипы, пинг и «Начать игру».
struct TopServerCard: View {
    let server: FogplayComputer
    let badge: String
    let note: String
    let action: () -> Void

    private var badgeColor: Color {
        switch badge {
        case "Лучшая цена": return Theme.iosGreen
        case "Выбор геймеров": return Theme.tint
        default: return Theme.iosPurple
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(badge)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(badgeColor, in: Capsule())

            Text(note)
                .font(.system(size: 13))
                .foregroundStyle(Theme.labelSecondary)

            HStack(spacing: 4) {
                Text(price)
                    .font(Theme.priceLarge)
                    .foregroundStyle(.white)
                    .monospacedDigit()
                Text("₽/час")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.6))
            }

            VStack(alignment: .leading, spacing: 6) {
                SpecRow(symbol: "cpu", label: "CPU", value: server.cpu ?? "—")
                SpecRow(symbol: "memorychip", label: "GPU", value: server.gpu ?? "—")
            }

            ServerChips(server: server)

            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "wifi")
                        .font(.system(size: 13))
                    Text(pingText)
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(pingColor)

                Spacer(minLength: 12)

                TintButton(title: "Начать игру", symbol: "play.fill", action: action)
            }
        }
        .padding(16)
        .frame(width: 256, alignment: .leading)
        // Контентный слой — стандартный материал, не Liquid Glass.
        .background(.ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var price: String {
        server.displayPrice.map { PriceFormat.perHour($0) } ?? "—"
    }

    private var pingText: String {
        server.bestPing.map { "\($0) мс" } ?? "—"
    }

    /// pingColor концепта: <20 зелёный, <30 жёлтый, иначе оранжевый.
    private var pingColor: Color {
        guard let ping = server.bestPing else { return Theme.labelSecondary }
        if ping < 20 { return Theme.iosGreen }
        if ping < 30 { return Theme.iosYellow }
        return Theme.iosOrange
    }
}

// MARK: - Строка списка серверов (ServerRow)

/// `ServerRow` концепта: «Сервер <id>», цена, характеристики, чипы,
/// пинг и кнопка «Играть».
struct ServerRow: View {
    let server: FogplayComputer
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Сервер \(server.name)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer(minLength: 12)
                HStack(spacing: 2) {
                    Text(price)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text("₽/час")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.6))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                SpecRow(symbol: "cpu", label: "CPU", value: server.cpu ?? "—")
                SpecRow(symbol: "memorychip", label: "GPU", value: server.gpu ?? "—")
            }

            ServerChips(server: server)

            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "wifi")
                        .font(.system(size: 13))
                    Text("Пинг \(pingText)")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(pingColor)

                Spacer(minLength: 12)

                TintButton(title: "Играть", symbol: "play.fill", action: action)
            }
        }
        .padding(14)
    }

    private var price: String {
        server.displayPrice.map { PriceFormat.perHour($0) } ?? "—"
    }

    private var pingText: String {
        server.bestPing.map { "\($0) мс" } ?? "—"
    }

    private var pingColor: Color {
        guard let ping = server.bestPing else { return Theme.labelSecondary }
        if ping < 20 { return Theme.iosGreen }
        if ping < 30 { return Theme.iosYellow }
        return Theme.iosOrange
    }
}

// MARK: - Компактная карточка сервера (секция «Все серверы»)

/// Карточка сервера для горизонтальной секции на «Главной»: название,
/// пинг, GPU и цена — данные те же, что в списке на экране игры.
struct HomeServerCard: View {
    let server: FogplayComputer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.tint)
                Text(server.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            HStack(spacing: 4) {
                Image(systemName: "wifi")
                    .font(.system(size: 11))
                Text(server.bestPing.map { "\($0) мс" } ?? "—")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
            }
            .foregroundStyle(pingColor)
            Text(server.gpu ?? "—")
                .font(.system(size: 12))
                .foregroundStyle(Theme.labelSecondary)
                .lineLimit(1)
            Text(PriceFormat.perHour(server.displayPrice))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .padding(14)
        .frame(width: 168, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
    }

    private var pingColor: Color {
        guard let ping = server.bestPing else { return Theme.labelSecondary }
        if ping < 20 { return Theme.iosGreen }
        if ping < 30 { return Theme.iosYellow }
        return Theme.iosOrange
    }
}

// MARK: - Строка настроек (profile-screen.tsx)

/// Строка настроек концепта: иконка 30px на tint, подпись, значение,
/// шеврон.
struct SettingsRow: View {
    let symbol: String
    let label: String
    var iconColor: Color = Theme.tint
    var textColor: Color = .white
    var value: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(iconColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text(label)
                    .font(.system(size: 16))
                    .foregroundStyle(textColor)

                Spacer(minLength: 12)

                if let value {
                    Text(value)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.labelSecondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.labelTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.clear)
        }
        .buttonStyle(.plain)
    }
}

/// Группированный список концепта (`bg-fills-2` + `divide-separator`).
struct GroupedList<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(Theme.fill2, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .clipped()
        .padding(.horizontal, Theme.gutter)
    }
}

// MARK: - Состояние (загрузка / пусто)

struct EmptyState: View {
    let text: String
    var symbol: String = "tray"

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 32))
                .foregroundStyle(Theme.labelSecondary)
            Text(text)
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }
}

struct LoadingState: View {
    var text: String = "Загружаем…"

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(Theme.tint)
                .scaleEffect(1.3)
            Text(text)
                .font(Theme.body)
                .foregroundStyle(Theme.labelSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }
}

/// Состояние ошибки: текст ошибки API (а не молчаливый пустой список) и
/// кнопка «Повторить».
struct ErrorState: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30))
                .foregroundStyle(Theme.iosOrange)
            Text("Не удалось загрузить")
                .font(Theme.bodyLarge)
                .foregroundStyle(.white)
            Text(message)
                .font(Theme.bodyMedium)
                .foregroundStyle(Theme.labelSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            TintButton(title: "Повторить", symbol: "arrow.clockwise", action: retry)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

/// Переключатель «Свой аккаунт Steam» — функция tvOS-версии, перенесённая
/// в этот дизайн (в APK это `FogSwitchView`).
struct SteamControls: View {
    @Binding var isOn: Bool
    let helpAction: () -> Void

    var body: some View {
        HStack(spacing: 20) {
            Button {
                isOn.toggle()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isOn ? "checkmark.square.fill" : "square")
                        .font(.system(size: 22))
                        .foregroundStyle(isOn ? Theme.tint : Theme.labelSecondary)
                    Text("Свой аккаунт Steam")
                        .font(Theme.body)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.fill3, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOn ? "включено" : "выключено")

            Button {
                helpAction()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14))
                    Text("Как играть в Steam?")
                        .font(Theme.bodyMedium)
                }
                .foregroundStyle(Theme.tint)
            }
            .buttonStyle(.plain)
        }
    }
}