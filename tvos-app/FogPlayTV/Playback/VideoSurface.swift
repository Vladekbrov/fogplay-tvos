import SwiftUI

#if canImport(WebRTC)
import WebRTC
#endif

/// SwiftUI-обёртка над поверхностью рендера видео.
///
/// С реальным GoogleWebRTC это `RTCMTLVideoView` (Metal); без фреймворка —
/// чёрный плейсхолдер, чтобы UI собирался и работал всегда.
///
/// `fill` — масштаб: `true` растягивает картинку на весь экран (стрим
/// приходит в своём соотношении, например 16:10, а экран Apple TV — 16:9,
/// и по рамке видны чёрные поля), `false` — показывает целиком по рамке.
struct VideoSurface: UIViewRepresentable {

    let fill: Bool
    let onViewReady: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view: UIView
        #if canImport(WebRTC)
        let metalView = RTCMTLVideoView()
        metalView.videoContentMode = fill ? .scaleAspectFill : .scaleAspectFit
        view = metalView
        #else
        view = UIView()
        view.backgroundColor = .black
        #endif
        onViewReady(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        #if canImport(WebRTC)
        if let metalView = uiView as? RTCMTLVideoView {
            metalView.videoContentMode = fill ? .scaleAspectFill : .scaleAspectFit
        }
        #endif
    }
}