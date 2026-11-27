import SwiftUI
import FogPlayCore

/// Экран стрима: поверхность видео + оверлей состояния + текстовый ввод.
///
/// Ввод с геймпада/Siri Remote идёт мимо UI (`GameControllerInput` →
/// data channel), здесь — только отображение и текстовая отправка.
struct StreamView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var text: String = ""
    @FocusState private var textFocused: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            VideoSurface { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()

            VStack {
                Spacer()
                overlay
            }
        }
    }

    private var overlay: some View {
        VStack(spacing: 22) {
            HStack(spacing: 36) {
                stat(title: "FPS", value: "\(controller.stats.fps)")
                stat(title: "Разрешение", value: controller.stats.resolution)
                stat(title: "Пресет", value: controller.stats.preset)
                stat(title: "Геймпад", value: controller.isGamepadConnected ? "подключён" : "нет")
                stat(title: "Сессия", value: stateLabel)
            }

            HStack(spacing: 20) {
                TextField("Текст для ввода в игре", text: $text)
                    .focused($textFocused)
                    .frame(width: 520, height: 52)
                    .submitLabel(.send)
                    .onSubmit {
                        controller.sendText(text)
                        text = ""
                    }

                Button("Отправить") {
                    controller.sendText(text)
                    text = ""
                    textFocused = false
                }
                .buttonStyle(.bordered)

                Button("Завершить") { controller.stopStream() }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            }

            Text(controller.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let error = controller.errorText {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 760)
            }

            if let url = controller.logURL {
                Text("Журнал: \(url)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(40)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .padding(60)
    }

    private var stateLabel: String {
        switch controller.sessionState {
        case .streaming: return "идёт"
        case .negotiating: return "согласование"
        case .connecting, .connected: return "подключение"
        case .failed: return "ошибка"
        case .finished: return "завершена"
        default: return "—"
        }
    }

    private func stat(title: String, value: String) -> some View {
        VStack(spacing: 6) {
            Text(title.uppercased())
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "—" : value)
                .font(.headline)
        }
    }
}