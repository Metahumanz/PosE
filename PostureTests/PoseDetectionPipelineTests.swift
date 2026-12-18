import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Posture

private final class BundleToken {}

private let visionPoseAvailable: Bool = {
    #if targetEnvironment(simulator)
    false
    #else
    true
    #endif
}()

enum FixtureError: Error {
    case missing(String)
    case unreadable(String)
}

@Suite("PoseDetectionPipeline")
struct PoseDetectionPipelineTests {
    // iOS 模拟器缺少 Vision 人体姿态所需计算设备，真机执行；模拟器环境下用 macOS 宿主
    // 运行 `Scripts/verify_pose_pipeline.sh` 对同一套生产代码做真实图片/视频算法验证。
    @Test("真实图片：Vision 关键点 → 分类器", .enabled(if: visionPoseAvailable))
    func realImages() async throws {
        let service = PoseDetectionService()
        let standardURL = try fixtureURL(name: "standard_012", ext: "jpg")
        let forwardURL = try fixtureURL(name: "forwardhead_010", ext: "jpg")

        let standardFrame = try await detect(imageAt: standardURL, service: service)
        let forwardFrame = try await detect(imageAt: forwardURL, service: service)

        let classifier = PostureClassifier(calibration: .uncalibrated)
        let standardMetrics = classifier.metrics(from: standardFrame)
        let forwardMetrics = classifier.metrics(from: forwardFrame)
        print("[REAL_IMAGE] standard_012 source=\(standardFrame.source.rawValue) joints=\(standardFrame.joints.count) metrics=\(standardMetrics) class=\(classifier.classify(standardFrame))")
        print("[REAL_IMAGE] forwardhead_010 source=\(forwardFrame.source.rawValue) joints=\(forwardFrame.joints.count) metrics=\(forwardMetrics) class=\(classifier.classify(forwardFrame))")

        #expect(standardFrame.source == .image)
        #expect(standardFrame.joints.count >= 8)
        #expect(forwardFrame.joints.count >= 8)
        #expect(standardMetrics.trunkLeanDegrees != nil)
        #expect(forwardMetrics.trunkLeanDegrees != nil)
        #expect(forwardMetrics.headForwardRatio != nil)
        if case .posture(.standard, _) = classifier.classify(standardFrame) {
            // 期望标准坐姿样本被判为标准
        } else {
            Issue.record("标准坐姿真实图片未判为标准")
        }
        if case .posture(.forwardHead, _) = classifier.classify(forwardFrame) {
            // 期望前倾样本被判为颈部前倾
        } else {
            Issue.record("颈部前倾真实图片未判为颈部前倾")
        }
    }

    @Test("测试视频：AVAssetReader 逐帧识别并分类", .enabled(if: visionPoseAvailable))
    func videoPipeline() async throws {
        let url = try fixtureURL(name: "posture_demo", ext: "mp4")
        let processor = VideoPoseProcessor()
        let frames = try await processor.frames(from: url)
        let classifier = PostureClassifier(calibration: .uncalibrated)

        let firstHalf = frames.filter { $0.timestamp < 2.0 }
        let secondHalf = frames.filter { $0.timestamp >= 2.0 }
        print("[VIDEO] total=\(frames.count) firstHalf=\(firstHalf.count) secondHalf=\(secondHalf.count)")
        for frame in (frames.prefix(3) + frames.filter({ $0.timestamp >= 2.0 }).prefix(3)) {
            print("[VIDEO] t=\(String(format: "%.2f", frame.timestamp)) joints=\(frame.joints.count) metrics=\(classifier.metrics(from: frame)) class=\(classifier.classify(frame))")
        }

        #expect(frames.count >= 10)
        #expect(frames.allSatisfy { $0.source == .video })
        #expect(!firstHalf.isEmpty)
        #expect(!secondHalf.isEmpty)
        #expect(firstHalf.allSatisfy { !$0.joints.isEmpty })
        #expect(secondHalf.allSatisfy { !$0.joints.isEmpty })
        #expect(secondHalf.allSatisfy {
            if case .posture(.forwardHead, _) = classifier.classify($0) { return true }
            return false
        })
    }

    // MARK: - Helpers

    private func fixtureURL(name: String, ext: String) throws -> URL {
        guard let url = Bundle(for: BundleToken.self).url(forResource: name, withExtension: ext) else {
            throw FixtureError.missing("\(name).\(ext)")
        }
        return url
    }

    private func detect(imageAt url: URL, service: PoseDetectionService) async throws -> PoseFrame {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw FixtureError.unreadable(url.lastPathComponent)
        }
        guard let frame = try await service.detect(in: image, source: .image) else {
            throw FixtureError.missing("Pose for \(url.lastPathComponent)")
        }
        return frame
    }
}
