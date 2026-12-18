import CoreGraphics
import CoreVideo
import Vision

struct DetectedJoint: Sendable {
    let name: HumanBodyPoseObservation.JointName
    /// Vision 归一化坐标，原点在左下角。
    let location: CGPoint
    let confidence: Float
}

struct PoseDetection: Sendable {
    let joints: [DetectedJoint]
    let confidence: Float
}

struct PoseDetectionService: Sendable {
    /// 处理已定向为竖屏的像素缓冲区，返回置信度最高的人体姿态。
    func detect(in pixelBuffer: CVPixelBuffer) async throws -> PoseDetection? {
        let request = DetectHumanBodyPoseRequest()
        let observations = try await request.perform(on: pixelBuffer, orientation: .up)
        guard let observation = observations.max(by: { $0.confidence < $1.confidence }) else {
            return nil
        }
        let joints = observation.availableJointNames.compactMap { name -> DetectedJoint? in
            guard let joint = observation.joint(for: name) else { return nil }
            return DetectedJoint(name: name, location: joint.location.cgPoint, confidence: joint.confidence)
        }
        return PoseDetection(joints: joints, confidence: observation.confidence)
    }
}

struct PostureAnalysis: Equatable, Sendable {
    let state: PostureState
    let trunkAngleDegrees: Double?
}

/// Phase 0 的最基础姿态判定：肩中点与髋中点连线相对竖直方向的夹角。
enum PostureAnalyzer {
    private static let minimumConfidence: Float = 0.3
    private static let leaningThresholdDegrees: Double = 20

    /// - Parameter imageAspect: 定向后画面宽/高
    static func analyze(_ detection: PoseDetection?, imageAspect: CGFloat) -> PostureAnalysis {
        guard let detection else {
            return PostureAnalysis(state: .noPerson, trunkAngleDegrees: nil)
        }
        let confident = detection.joints.filter { $0.confidence >= minimumConfidence }
        let byName = Dictionary(uniqueKeysWithValues: confident.map { ($0.name, $0) })
        guard let leftShoulder = byName[.leftShoulder], let rightShoulder = byName[.rightShoulder],
              let leftHip = byName[.leftHip], let rightHip = byName[.rightHip] else {
            return PostureAnalysis(state: .detecting, trunkAngleDegrees: nil)
        }

        let shoulder = CGPoint(
            x: (leftShoulder.location.x + rightShoulder.location.x) / 2,
            y: (leftShoulder.location.y + rightShoulder.location.y) / 2
        )
        let hip = CGPoint(
            x: (leftHip.location.x + rightHip.location.x) / 2,
            y: (leftHip.location.y + rightHip.location.y) / 2
        )
        let dx = (shoulder.x - hip.x) * imageAspect
        let dy = shoulder.y - hip.y
        guard abs(dy) > 0.0001 else {
            return PostureAnalysis(state: .detecting, trunkAngleDegrees: nil)
        }

        let rawDegrees = abs(atan2(dx, dy) * 180 / .pi)
        let angle = min(rawDegrees, 180 - rawDegrees)
        let state: PostureState = angle >= leaningThresholdDegrees ? .leaning : .good
        return PostureAnalysis(state: state, trunkAngleDegrees: angle)
    }
}
