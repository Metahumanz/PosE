import AVFoundation
import CoreMedia
import CoreVideo
import Foundation

enum VideoPoseError: Error, LocalizedError {
    case noVideoTrack
    case readFailed

    var errorDescription: String? {
        switch self {
        case .noVideoTrack: "视频文件中没有视频轨道"
        case .readFailed: "读取视频帧失败"
        }
    }
}

/// 录制视频离线处理：AVAssetReader 逐帧 → Vision 关键点 → [PoseFrame]。
struct VideoPoseProcessor: Sendable {
    let detector: PoseDetectionService

    init(detector: PoseDetectionService = PoseDetectionService()) {
        self.detector = detector
    }

    func frames(from url: URL) async throws -> [PoseFrame] {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw VideoPoseError.noVideoTrack
        }

        let reader = try AVAssetReader(asset: asset)
        let outputSettings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: outputSettings)
        let provider = reader.outputProvider(for: output)
        try reader.start()
        defer {
            if reader.status == .reading {
                reader.cancelReading()
            }
        }

        var frames: [PoseFrame] = []
        while let sampleBuffer = try await provider.next() {
            let seconds = CMTimeGetSeconds(sampleBuffer.presentationTimeStamp)
            let timestamp = seconds.isFinite ? max(seconds, 0) : 0
            guard let box = sampleBuffer.withUnsafeSampleBuffer({ buffer -> PixelBufferBox? in
                guard let pixelBuffer = CMSampleBufferGetImageBuffer(buffer) else { return nil }
                return PixelBufferBox(buffer: pixelBuffer)
            }) else {
                continue
            }
            if let frame = try await detector.detect(
                in: box.buffer,
                timestamp: timestamp,
                source: .video
            ) {
                frames.append(frame)
            }
        }

        if reader.status == .failed {
            throw reader.error ?? VideoPoseError.readFailed
        }
        return frames
    }
}
