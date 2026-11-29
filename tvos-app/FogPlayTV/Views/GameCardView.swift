import SwiftUI
import Foundation
import FogPlayCore

/// Карточка игры для каталога: обложка 16:9, значки (облачные сейвы и
/// геймпад — только если игра правда поддерживает), название и цена.
///
/// По `tvos-design`: подъём и параллакс на фокусе даёт система через
/// `.buttonStyle(.card)` (FOCUS-01/04) — свои `focusScale` и стекло
/// поверх не добавляем. Значки — контент поверх картинки, поэтому
/// `.ultraThinMaterial`, а не Liquid Glass.
struct GameCardView: View {
    let game: FogplayGame
    let action: () -> Void

    /// Размер кружка-значка.
    private let badgeSize: CGFloat = 44
    /// Высота блока названия: две строки `DS.cardTitle` (headline на tvOS
    /// ≈ 38pt, line height ≈ 44pt). Блок обязан вместить обе строки: если
    /// высоты не хватит, SwiftUI ужимает текст до одной строки и режет
    /// название многоточием — именно это и происходило.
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
                Text(priceText)
                    .font(DS.cardSubtitle)
                    .foregroundStyle(.secondary)
            }
            .padding(8)
        }
        .buttonStyle(.card)
        // ACCESS-01/02: метка — название игры, подсказка — что делает нажатие.
        .accessibilityLabel(game.name)
        .accessibilityHint("Открывает экран выбора сервера")
    }

    // MARK: - Обложка

    /// Обложка 16:9 (DISTANCE-04). Пока картинка не загружена —
    /// `DS.cardBackground`, чтобы карточки не «прыгали» и фокусная цель
    /// не меняла размер (FOCUS-05). Скругление — `DS.radiusCard`.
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

    // MARK: - Значки на обложке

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

    /// Кружок-значок на обложке. Это контент поверх картинки — материал,
    /// а не Liquid Glass (стекло только для функциональных элементов).
    private func badge(symbol: String, title: String) -> some View {
        Image(systemName: symbol)
            .font(DS.badge)
            .foregroundStyle(.white)
            .frame(width: badgeSize, height: badgeSize)
            .background(.ultraThinMaterial, in: Circle())
            .accessibilityLabel(title)
    }

    // MARK: - Цена

    /// Цена на карточке: «от N ₽/час» по `min_price` игры. Если цены
    /// нет — понятная надпись, а не пустое место.
    private var priceText: String {
        guard let price = game.minPrice else { return "Цена по тарифу" }
        let amount = Self.priceFormatter.string(from: NSNumber(value: price)) ?? "\(Int(price))"
        return "от \(amount) ₽/час"
    }

    /// Формат цены: «120», а не «120.00».
    private static let priceFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()
}