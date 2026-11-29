
import SwiftUI

/// The streaming screen, displaying the video feed and providing control options.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController

    var body: some View {
        ZStack {
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .edgesIgnoringSafeArea(.all)

            if controller.metricsEnabled {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Ping: \(controller.streamMetrics.ping) ms")
                    Text("FPS: \(controller.streamMetrics.fps)")
                    Text("Frame Drops: \(controller.streamMetrics.frameDrops)")
                    Text("Resolution: \(controller.streamMetrics.resolution)")
                }
                .font(Theme.caption.monospaced())
                .foregroundColor(.white)
                .padding()
                .background(Color.black.opacity(0.5))
                .cornerRadius(10)
                .position(x: 100, y: 100)
            }

            if controller.streamMenuOpen {
                VStack(spacing: Theme.spacing) {
                    Button("Метрики") {
                        controller.toggleMetrics()
                    }
                    Button("Полноэкранный режим") {
                        controller.toggleVideoFill()
                    }
                    Button("Выход", role: .destructive) {
                        controller.closeStreamMenu()
                        controller.stopStream()
                    }
                }
                .font(Theme.body)
                .padding()
                .background(
                    #available(tvOS 26, *) ?
                    Material.ultraThinMaterial.opacity(0.65) :
                    Color.black.opacity(0.5)
                )
                .cornerRadius(15)
                .position(x: 100, y: 200)
            }
        }
        .onAppear {
            controller.streamMenuOpen = false
        }
    }
}
