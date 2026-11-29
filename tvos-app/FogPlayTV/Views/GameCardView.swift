import SwiftUI
import Foundation
import FogPlayCore

/// Карточка игры каталога: обложка 16:9, метки (облачные сейвы и геймпад),
/// название и цена. Одна и та же карточка — в «Играх» и в «Библиотеке».
///
/// По навыку `tvos-design`: подъём, тень и параллакс при фокусе даёт
/// система через `.buttonStyle(.card)` (FOCUS-01/04), поэтому ручных
/// масштабов (`focusScale`) и ручного стекла здесь нет вовсе — на tvOS
/// кнопки получают стекло от системы в момент фокуса (навык
/// `liquid-glass`). Метки — это содержимое карточки поверх картинки, им
/// положен материал `.ultraThinMaterial`, а не Liquid Glass.
struct GameCardView: View {
    let game: FogplayGame
    let action: () -> Void

    /// Сторона кружка метки на обложке.
    private let badgeSize: CGFloat = 44

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                cover
                Text(game.name)
                    .font(DS.cardTitle)
                    .lineLimit(1)
                Text(priceText)
                    .font(DS.cardSubtitle)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.card)
        // ACCESS-01/02: подпись кнопки — название игры, подсказка
        // объясняет, что будет по нажатию.
        .accessibilityLabel(game.name)
        .accessibilityHint("Выбрать компьютер и начать сессию")
    }

    // MARK: - Обложка

    /// Обложка 16:9 (DISTANCE-04). Пока картинка грузится или её нет —
    /// ровное поле `DS.cardBackground`, чтобы карточки сетки не «прыгали»
    /// и цель фокуса оставалась постоянной (FOCUS-05). Скругление — токен
    /// `DS.radiusCard`, обрезка по краям самой обложки.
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

    /// Первая обложка игры. Сервер отдаёт и абсолютные ссылки, и пути вида
    /// `/media/...` — последние дотягиваем до хоста контента.
    private var coverURL: URL? {
        guard let raw = game.images.first(where: { !$0.isEmpty }) else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: raw, relativeTo: FogPlayHost.fogplay.baseURL)
    }

    // MARK: - Метки на обложке

    /// Облачные сейвы (`saves_online == "1"`) и поддержка геймпада
    /// (`gamepad == "1"`): показываем только то, что сервер реально
    /// прислал, иначе метки врут о функциях игры.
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

    /// Кружок с пиктограммой поверх обложки. Это содержимое карточки над
    /// картинкой, поэтому материал `.ultraThinMaterial`, а не Liquid Glass
    /// (навык `liquid-glass`: стекло — только для функциональных элементов
    /// управления, контенту положены обычные материалы).
    private func badge(symbol: String, title: String) -> some View {
        Image(systemName: symbol)
            .font(DS.badge)
            .foregroundStyle(.white)
            .frame(width: badgeSize, height: badgeSize)
            .background(.ultraThinMaterial, in: Circle())
            .accessibilityLabel(title)
    }

    // MARK: - Цена

    /// Цена на карточке: «от N ₽/час» по `min_price` каталога. Если сервер
    /// не прислал цену — честно пишем, что она по тарифу.
    private var priceText: String {
        guard let price = game.minPrice else { return "цена по тарифу" }
        let amount = Self.priceFormatter.string(from: NSNumber(value: price)) ?? "\(Int(price))"
        return "от \(amount) ₽/час"
    }

    /// Рубли без копеек: «120», а не «120.00».
    private static let priceFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()
}