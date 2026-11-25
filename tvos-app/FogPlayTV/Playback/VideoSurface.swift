import SwiftUI

#if canImport(WebRTC)
import WebRTC
#endif

/// SwiftUI-обёртка над поверхностью рендера видео.
///
/// С реальным GoogleWebRTC это `RTCMTLVideoView` (Metal); без фреймворка —
/// чёрный плейсхолдер, чтобы UI собирался и работал всегда.
struct VideoSurface: UIViewRepresentable {

    let onViewReady: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view: UIView
        #if canImport(WebRTC)
        let metalView = RTCMTLVideoView()
        metalView.videoContentMode = .scaleAspectFit
        view = metalView
        #else
        view = UIView()
        view.backgroundColor = .black
        #endif
        onViewReady(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}