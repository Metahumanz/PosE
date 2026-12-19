import AVFoundation
import CoreMedia
import CoreVideo

/// 摄像头输入源：AVCaptureSession 采集 → Vision 关键点 → PoseFrame 回调。
@MainActor
final class CameraPoseFrameSource: PoseFrameSource {
    typealias Detector = @MainActor (CVPixelBuffer, TimeInterval) async throws -> PoseFrame

    let kind: PoseSourceKind = .camera
    var onFrame: ((PoseFrame) -> Void)?
    /// 检测执行异常回调；正常无人结果通过空关键点帧走 onFrame，不触发此回调。
    var onDetectionError: ((String) -> Void)?

    let session = AVCaptureSession()
    let isFrontCamera: Bool

    private let detector: Detector
    private var camera: CameraService?
    private var isProcessingFrame = false
    private var startTime: CFTimeInterval = 0

    init(
        detector: @escaping Detector = { buffer, timestamp in
            try await PoseDetectionService().detectCameraFrame(
                in: buffer,
                timestamp: timestamp,
                source: .camera
            )
        }
    ) {
        self.detector = detector
        isFrontCamera = AVCaptureDevice.default(
            .builtInWideAngleCamera, for: .video, position: .front
        ) != nil
    }

    static var hasCameraDevice: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    func start() async {
        guard camera == nil else { return }
        startTime = CACurrentMediaTime()

        let camera = CameraService(session: session) { [weak self] sampleBuffer in
            let box = SampleBufferBox(buffer: sampleBuffer)
            Task { @MainActor in
                self?.process(sampleBuffer: box.buffer)
            }
        }
        self.camera = camera
        await camera.start()
    }

    func stop() {
        camera?.stop()
        camera = nil
    }

    private func process(sampleBuffer: CMSampleBuffer) {
        guard !isProcessingFrame, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        isProcessingFrame = true

        let timestamp = CACurrentMediaTime() - startTime
        let aspect = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
            / CGFloat(max(CVPixelBufferGetHeight(pixelBuffer), 1))
        let box = PixelBufferBox(buffer: pixelBuffer)

        Task { [weak self] in
            await self?.processDetection(
                pixelBuffer: box.buffer,
                timestamp: timestamp,
                imageAspect: aspect
            )
            await MainActor.run {
                self?.isProcessingFrame = false
            }
        }
    }

    /// 区分正常无人结果（空关键点帧）与检测执行异常（错误回调，不发出伪无人帧）。
    func processDetection(pixelBuffer: CVPixelBuffer, timestamp: TimeInterval, imageAspect: CGFloat) async {
        do {
            let frame = try await detector(pixelBuffer, timestamp)
            onFrame?(frame)
        } catch {
            onDetectionError?("姿态识别执行失败：\(error.localizedDescription)")
        }
    }
}
