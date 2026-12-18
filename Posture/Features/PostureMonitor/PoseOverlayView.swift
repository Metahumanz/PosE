import SwiftUI
import Vision

struct PoseOverlayView: View {
    let detection: PoseDetection?
    /// 定向后画面宽/高
    let imageAspect: CGFloat
    let isMirrored: Bool

    private static let minimumConfidence: Float = 0.3

    private static let bones: [(HumanBodyPoseObservation.JointName, HumanBodyPoseObservation.JointName)] = [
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
            guard let detection else { return }
            let jointMap = Dictionary(
                uniqueKeysWithValues: detection.joints
                    .filter { $0.confidence >= Self.minimumConfidence }
                    .map { ($0.name, $0) }
            )

            for (start, end) in Self.bones {
                guard let a = jointMap[start], let b = jointMap[end] else { continue }
                var path = Path()
                path.move(to: viewPoint(a.location, in: size))
                path.addLine(to: viewPoint(b.location, in: size))
                context.stroke(
                    path,
                    with: .color(.green.opacity(0.9)),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
            }

            for joint in jointMap.values {
                let point = viewPoint(joint.location, in: size)
                let rect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: rect), with: .color(.yellow))
            }
        }
        .allowsHitTesting(false)
    }

    private func viewPoint(_ normalized: CGPoint, in size: CGSize) -> CGPoint {
        let x = isMirrored ? 1 - normalized.x : normalized.x
        let y = 1 - normalized.y // Vision 原点在左下，视图原点在左上

        // 与 AVCaptureVideoPreviewLayer 的 resizeAspectFill 保持一致
        let scale = max(size.width / imageAspect, size.height)
        let scaledWidth = imageAspect * scale
        let scaledHeight = scale
        let originX = (size.width - scaledWidth) / 2
        let originY = (size.height - scaledHeight) / 2
        return CGPoint(x: originX + x * scaledWidth, y: originY + y * scaledHeight)
    }
}
