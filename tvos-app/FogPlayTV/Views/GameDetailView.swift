import SwiftUI
import FogPlayCore

/// Карточка игры: обложка, название, цена с сайта, облачные сейвы, геймпад,
/// описание. Кнопка «Играть» ведёт на выбор компьютера (как на сайте).
struct GameDetailView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    let game: FogplayGame

    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    cover
                        .frame(height: 380)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                    Text(game.name)
                        .font(.title)
                        .bold()

                    Text(priceLabel)
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 16) {
                        savesBadge
                        gamepadBadge
                        if let score = game.metacriticScore {
                            Label("Metacritic \(score)", systemImage: "star.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let description = game.description, !description.isEmpty {
                        Text(description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(8)
                    }

                    Button("Играть") {
                        showPicker = true
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
                .padding(60)
            }
            .navigationTitle(game.name)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Назад") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            ComputerPickerView(game: game)
                .environmentObject(controller)
        }
    }

    private var priceLabel: String {
        guard let price = game.minPrice else { return "цена на сайте" }
        let text = price == price.rounded() ? String(Int(price)) : String(format: "%.0f", price)
        return "от \(text) ₽/час"
    }

    @ViewBuilder
    private var cover: some View {
        if let url = game.images.first.flatMap({ URL(string: $0) }) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    ZStack {
                        Rectangle().fill(Color.gray.opacity(0.25))
                        Image(systemName: "photo")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } else {
            ZStack {
                Rectangle().fill(Color.gray.opacity(0.25))
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var savesSupported: Bool { game.savesOnline == "1" }

    private var savesBadge: some View {
        Label(
            savesSupported ? "Облачные сейвы: есть" : "Облачных сейвов нет",
            systemImage: savesSupported ? "icloud.fill" : "icloud.slash"
        )
        .font(.callout)
        .foregroundStyle(savesSupported ? .green : .secondary)
    }

    private var gamepadBadge: some View {
        Label(
            game.gamepad == "1" ? "Геймпад: поддерживается" : "Геймпад: не поддерживается",
            systemImage: game.gamepad == "1" ? "gamecontroller.fill" : "gamecontroller"
        )
        .font(.callout)
        .foregroundStyle(game.gamepad == "1" ? .primary : .secondary)
    }
}