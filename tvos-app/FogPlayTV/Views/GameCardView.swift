import SwiftUI
import Foundation
import FogPlayCore

/// Карточка игры каталога.
///
/// Структура — как в Android TV-версии (`card_game_tv.xml`) и на сайте:
/// постер 16:9, название в две строки, мета-блок (облачные сейвы + цена).
///
/// По `tvos-design`: подъём и параллакс на фокусе даёт система через
/// `.buttonStyle(.card)` (FOCUS-01/04) — свои масштабы и стекло поверх не
/// добавляем. Значки — контент поверх картинки, поэтому материал
/// `.ultraThinMaterial`, а не Liquid Glass.
struct GameCardView: View {
    let game: FogplayGame
    let action: () -> Void

    /// Размер кружка-значка.
    private let badgeSize: CGFloat = 44
    /// Высота блока названия: две строки `DS.cardTitle` (headline на tvOS
    /// ≈ 38pt, line height ≈ 44pt). Блок обязан вместить обе строки — иначе
    /// SwiftUI ужимает текст до одной строки и режет название многоточием.
    private let nameHeight: CGFloat = 92

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                cover
                Text(game.name)
                    .font(DS.cardTitle)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(height: nameHeight, alignment: .topLeading)
                meta
            }
            .padding(8)
        }
        .buttonStyle(.card)
        // ACCESS-01/02: метка — название игры, подсказка — что делает нажатие.
        .accessibilityLabel(game.name)
        .accessibilityHint("Открывает экран выбора сервера")
    }

    // MARK: - Постер

    /// Постер 16:9 (DISTANCE-04). Пока картинка не загружена —
    /// `DS.cardBackground`, чтобы карточки не «прыгали» и фокусная цель не
    /// меняла размер (FOCUS-05).
    private var cover: some View {
        ZStack(alignment: .topTrailing) {
            coverImage
            badges
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous))
    }

    @ViewBuilder
    private var coverImage: some View {
        if let url = coverURL {
            AsyncImage(url: url) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                DS.cardBackground
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            DS.cardBackground
        }
    }

    /// Адрес обложки. Если сервер отдал относительный путь `/media/...` —
    /// достраиваем его к базовому адресу API.
    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: FogPlayHost.fogplay.baseURL)
    }

    // MARK: - Значки на постере

    /// Значок облачных сейвов (`saves_online == "1"`) и значок геймпада
    /// (`gamepad == "1"`): рисуем только то, что игра правда умеет.
    @ViewBuilder
    private var badges: some View {
        if showsSaves || showsGamepad {
            HStack(spacing: 8) {
                if showsSaves {
                    badge(symbol: "icloud.and.arrow.up", title: "Облачные сейвы")
                }
                if showsGamepad {
                    badge(symbol: "gamecontroller", title: "Геймпад")
                }
            }
            .padding(10)
        }
    }

    private var showsSaves: Bool { game.savesOnline == "1" }

    private var showsGamepad: Bool { game.gamepad == "1" }

    private func badge(symbol: String, title: String) -> some View {
        Image(systemName: symbol)
            .font(DS.badge)
            .foregroundStyle(.white)
            .frame(width: badgeSize, height: badgeSize)
            .background(.ultraThinMaterial, in: Circle())
            .accessibilityLabel(title)
    }

    // MARK: - Мета-блок

    /// Мета-блок как на сайте: цена за час. Поддержка сейвов уже показана
    /// значком на постере — дублировать её текстом в узкой карточке значило
    /// ломать строку («от 35 / ₽/час»).
    private var meta: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(DS.priceText(game.minPrice))
                .font(DS.cardSubtitle)
                .foregroundStyle(DS.textSecondary)
                .lineLimit(1)
                .monospacedDigit()

            Spacer(minLength: 8)

            if game.metacriticScore != nil {
                Image(systemName: "star.fill")
                    .font(DS.badge)
                    .foregroundStyle(DS.brand)
            }
        }
    }
}