import SwiftUI

enum PoseOverlayMapping: Sendable {
    case fill
    case fit
}

struct PoseOverlayView: View {
    let frame: PoseFrame?
    let isMirrored: Bool
    /// 演示数据源无真实画面可对齐，可将骨架整体下移避免头部被导航栏/状态条遮挡。
    var verticalOffset: CGFloat = 0
    /// fill 对应摄像头 resizeAspectFill；fit 对应场景回放视频 resizeAspect。
    var mapping: PoseOverlayMapping = .fill

    private static let minimumConfidence: Float = 0.3

    private static let bones: [(PoseJointName, PoseJointName)] = [
        (.nose, .neck),
        (.leftEye, .nose), (.rightEye, .nose),
        (.leftEar, .leftEye), (.rightEar, .rightEye),
        (.neck, .leftShoulder), (.neck, .rightShoulder),
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)
    ]

    var body: some View {
        Canvas { context, size in
            guard let frame, !frame.joints.isEmpty else { return }
            let jointMap = Dictionary(
                uniqueKeysWithValues: frame.joints
                    .filter { $0.confidence >= Self.minimumConfidence }
                    .map { ($0.name, $0) }
            )

            for (start, end) in Self.bones {
                guard let a = jointMap[start], let b = jointMap[end] else { continue }
                var path = Path()
                path.move(to: viewPoint(a.location, in: size, aspect: frame.imageAspect))
                path.addLine(to: viewPoint(b.location, in: size, aspect: frame.imageAspect))
                context.stroke(
                    path,
                    with: .color(.green.opacity(0.9)),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
            }

            for joint in jointMap.values {
                let point = viewPoint(joint.location, in: size, aspect: frame.imageAspect)
                let rect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: rect), with: .color(.yellow))
            }
        }
        .allowsHitTesting(false)
    }

    private func viewPoint(_ normalized: CGPoint, in size: CGSize, aspect: CGFloat) -> CGPoint {
        let x = isMirrored ? 1 - normalized.x : normalized.x
        let y = 1 - normalized.y // Vision 原点在左下，视图原点在左上

        // 与视频层的显示模式保持一致：fill = resizeAspectFill，fit = resizeAspect
        let scale: CGFloat
        switch mapping {
        case .fill:
            scale = max(size.width / aspect, size.height)
        case .fit:
            scale = min(size.width / aspect, size.height)
        }
        let scaledWidth = aspect * scale
        let scaledHeight = scale
        let originX = (size.width - scaledWidth) / 2
        let originY = (size.height - scaledHeight) / 2
        return CGPoint(x: originX + x * scaledWidth, y: originY + y * scaledHeight + verticalOffset)
    }
}
