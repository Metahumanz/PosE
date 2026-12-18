import CoreGraphics
import CoreVideo
import ImageIO
import Vision

/// Vision 适配层：把像素缓冲区或真实图片转换为与框架无关的 PoseFrame。
/// 真机与外接 macOS 宿主使用 iOS 18+ / macOS 15+ 的 `DetectHumanBodyPoseRequest`。
struct PoseDetectionService: Sendable {
    func detect(
        in pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation = .up,
        timestamp: TimeInterval = 0,
        source: PoseSourceKind = .camera
    ) async throws -> PoseFrame? {
        let request = DetectHumanBodyPoseRequest()
        let observations = try await request.perform(on: pixelBuffer, orientation: orientation)
        let width = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let height = CGFloat(max(CVPixelBufferGetHeight(pixelBuffer), 1))
        return makeFrame(
            from: observations,
            timestamp: timestamp,
            imageAspect: width / height,
            source: source
        )
    }

    func detect(
        in image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        timestamp: TimeInterval = 0,
        source: PoseSourceKind = .image
    ) async throws -> PoseFrame? {
        let request = DetectHumanBodyPoseRequest()
        let observations = try await request.perform(on: image, orientation: orientation)
        let width = CGFloat(image.width)
        let height = CGFloat(max(image.height, 1))
        return makeFrame(
            from: observations,
            timestamp: timestamp,
            imageAspect: width / height,
            source: source
        )
    }

    private func makeFrame(
        from observations: [HumanBodyPoseObservation],
        timestamp: TimeInterval,
        imageAspect: CGFloat,
        source: PoseSourceKind
    ) -> PoseFrame? {
        guard let observation = observations.max(by: { $0.confidence < $1.confidence }) else {
            return nil
        }
        let joints = observation.availableJointNames.compactMap { name -> DetectedJoint? in
            guard let jointName = PoseJointName(rawValue: name.rawValue),
                  let joint = observation.joint(for: name) else {
                return nil
            }
            return DetectedJoint(name: jointName, location: joint.location.cgPoint, confidence: joint.confidence)
        }
        return PoseFrame(timestamp: timestamp, joints: joints, imageAspect: imageAspect, source: source)
    }
}
