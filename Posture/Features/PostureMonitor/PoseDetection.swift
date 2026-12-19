import CoreGraphics
import CoreVideo
import ImageIO
import Vision

/// Vision 适配层：把像素缓冲区或真实图片转换为与框架无关的 PoseFrame。
/// 真机与外接 macOS 宿主使用 iOS 18+ / macOS 15+ 的 `DetectHumanBodyPoseRequest`。
struct PoseDetectionService: Sendable {
    /// 返回 nil 表示 Vision 正常执行但画面中未检测到人体；throws 表示检测执行异常。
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

    /// 摄像头逐帧检测：正常无人时发出带实际时间戳的空关键点帧；检测执行异常则抛出错误。
    func detectCameraFrame(
        in pixelBuffer: CVPixelBuffer,
        timestamp: TimeInterval,
        source: PoseSourceKind = .camera
    ) async throws -> PoseFrame {
        let width = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let height = CGFloat(max(CVPixelBufferGetHeight(pixelBuffer), 1))
        if let frame = try await detect(
            in: pixelBuffer,
            orientation: .up,
            timestamp: timestamp,
            source: source
        ) {
            return frame
        }
        return PoseFrame(timestamp: timestamp, joints: [], imageAspect: width / height, source: source)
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
