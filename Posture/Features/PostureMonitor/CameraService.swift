import AVFoundation
import CoreMedia

/// 管理 AVCaptureSession，向前台姿态检测输出视频帧。
final class CameraService: NSObject, @unchecked Sendable {
    let session: AVCaptureSession
    private let sessionQueue = DispatchQueue(label: "com.metahumanz.Posture.camera.session")
    private let outputQueue = DispatchQueue(label: "com.metahumanz.Posture.camera.output")
    private let videoOutput = AVCaptureVideoDataOutput()
    private let onSampleBuffer: @Sendable (CMSampleBuffer) -> Void
    private var isConfigured = false

    init(
        session: AVCaptureSession,
        onSampleBuffer: @escaping @Sendable (CMSampleBuffer) -> Void
    ) {
        self.session = session
        self.onSampleBuffer = onSampleBuffer
        super.init()
    }

    func start() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            sessionQueue.async {
                self.configureIfNeeded()
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                continuation.resume()
            }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureIfNeeded() {
        guard !isConfigured else { return }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .hd1280x720

        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        guard let device,
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            return
        }
        session.addInput(input)

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.setSampleBufferDelegate(self, queue: outputQueue)
        guard session.canAddOutput(videoOutput) else { return }
        session.addOutput(videoOutput)

        // 将输出连接固定为竖屏方向，Vision 直接用 .up 处理像素缓冲区。
        if let connection = videoOutput.connection(with: .video),
           connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        isConfigured = true
    }
}

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        onSampleBuffer(sampleBuffer)
    }
}
