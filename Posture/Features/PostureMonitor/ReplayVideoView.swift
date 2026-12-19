import AVFoundation
import SwiftUI

/// 场景回放视频层：与 PoseOverlayView 的 fit 映射保持一致（aspect-fit 居中）。
struct ReplayVideoView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> ReplayPlayerContainerView {
        let view = ReplayPlayerContainerView()
        view.backgroundColor = .clear
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ uiView: ReplayPlayerContainerView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}

final class ReplayPlayerContainerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}
