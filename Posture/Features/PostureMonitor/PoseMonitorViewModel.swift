import AVFoundation
import CoreMedia
import CoreVideo
import Observation

private struct PixelBufferBox: @unchecked Sendable {
    let buffer: CVPixelBuffer
}

private struct SampleBufferBox: @unchecked Sendable {
    let buffer: CMSampleBuffer
}

@MainActor
@Observable
final class PoseMonitorViewModel {
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private var camera: CameraService?
    @ObservationIgnored private let detector = PoseDetectionService()

    private(set) var authorizationStatus: AVAuthorizationStatus
    private(set) var detection: PoseDetection?
    private(set) var analysis = PostureAnalysis(state: .noPerson, trunkAngleDegrees: nil)
    private(set) var jointCount = 0
    private(set) var framesPerSecond: Double = 0
    private(set) var imageAspect: CGFloat = 9.0 / 16.0
    private(set) var isFrontCamera = true
    private(set) var isRunning = false
    var errorMessage: String?

    @ObservationIgnored private var isProcessingFrame = false
    @ObservationIgnored private var lastFrameTimestamp: CFTimeInterval?
    @ObservationIgnored private var lastSnapshotDate = Date.distantPast

    init() {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }

    func start() async {
        if authorizationStatus == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationStatus = granted ? .authorized : .denied
        }
        guard authorizationStatus == .authorized else { return }
        guard camera == nil else { return }

        isFrontCamera = AVCaptureDevice.default(
            .builtInWideAngleCamera, for: .video, position: .front
        ) != nil

        let camera = CameraService(session: session) { [weak self] sampleBuffer in
            let box = SampleBufferBox(buffer: sampleBuffer)
            Task { @MainActor in
                self?.process(sampleBuffer: box.buffer)
            }
        }
        self.camera = camera
        await camera.start()
        isRunning = true
    }

    func stop() {
        camera?.stop()
        isRunning = false
    }

    private func process(sampleBuffer: CMSampleBuffer) {
        guard !isProcessingFrame,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        isProcessingFrame = true

        let bufferWidth = CVPixelBufferGetWidth(pixelBuffer)
        let bufferHeight = CVPixelBufferGetHeight(pixelBuffer)
        let aspect = bufferHeight > 0 ? CGFloat(bufferWidth) / CGFloat(bufferHeight) : 9.0 / 16.0
        let box = PixelBufferBox(buffer: pixelBuffer)
        let detector = detector

        Task { [weak self] in
            do {
                let detection = try await detector.detect(in: box.buffer)
                await MainActor.run {
                    self?.apply(detection: detection, imageAspect: aspect)
                }
            } catch {
                await MainActor.run {
                    self?.errorMessage = error.localizedDescription
                }
            }
            await MainActor.run {
                self?.isProcessingFrame = false
            }
        }
    }

    private func apply(detection: PoseDetection?, imageAspect: CGFloat) {
        self.detection = detection
        self.imageAspect = imageAspect
        errorMessage = nil

        analysis = PostureAnalyzer.analyze(detection, imageAspect: imageAspect)
        jointCount = detection?.joints.filter { $0.confidence >= 0.3 }.count ?? 0

        updateFPS()

        let now = Date()
        guard now.timeIntervalSince(lastSnapshotDate) >= 1 else { return }
        lastSnapshotDate = now
        let snapshot = PostureSnapshot(
            date: now,
            state: analysis.state,
            jointCount: jointCount,
            trunkAngleDegrees: analysis.trunkAngleDegrees
        )
        AppSettings.shared.record(snapshot)
    }

    private func updateFPS() {
        let now = CACurrentMediaTime()
        defer { lastFrameTimestamp = now }
        guard let last = lastFrameTimestamp, now > last else { return }
        let instant = 1 / (now - last)
        framesPerSecond = framesPerSecond == 0 ? instant : framesPerSecond * 0.9 + instant * 0.1
    }
}
