import AVFoundation
import CoreMedia
import CoreVideo

/// 摄像头输入源：AVCaptureSession 采集 → Vision 关键点 → PoseFrame 回调。
@MainActor
final class CameraPoseFrameSource: PoseFrameSource {
    let kind: PoseSourceKind = .camera
    var onFrame: ((PoseFrame) -> Void)?

    let session = AVCaptureSession()
    let isFrontCamera: Bool

    private let detector = PoseDetectionService()
    private var camera: CameraService?
    private var isProcessingFrame = false
    private var startTime: CFTimeInterval = 0

    init() {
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
        let box = PixelBufferBox(buffer: pixelBuffer)
        let detector = detector

        Task { [weak self] in
            let frame = try? await detector.detect(in: box.buffer, timestamp: timestamp, source: .camera)
            await MainActor.run {
                self?.isProcessingFrame = false
                if let frame {
                    self?.onFrame?(frame)
                }
            }
        }
    }
}
