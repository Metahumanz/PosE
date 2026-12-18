import CoreGraphics
import Foundation
import ImageIO

// 在 macOS 宿主上，用与 App 相同的生产代码（PoseDetectionService / PostureClassifier / VideoPoseProcessor）
// 对真实图片与测试视频执行姿态识别与分析。iOS 模拟器缺少 Vision 人体姿态计算设备时以此作为实际算法验证。

struct VerifyError: Error, CustomStringConvertible {
    let description: String
}

@main
struct VerifyPosePipeline {
    static func describe(_ classification: PostureClassification) -> String {
        switch classification {
        case .noPerson: "noPerson"
        case .insufficientData: "insufficientData"
        case .posture(let postureClass, _): postureClass.rawValue
        }
    }

    static func fmt(_ value: Double?) -> String {
        guard let value else { return "nil" }
        return String(format: "%.3f", value)
    }

    static func detectImage(at url: URL, service: PoseDetectionService) async throws -> PoseFrame {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw VerifyError(description: "无法读取图片 \(url.path)")
        }
        guard let frame = try await service.detect(in: image, source: .image) else {
            throw VerifyError(description: "未在图片中检测到人体 \(url.lastPathComponent)")
        }
        return frame
    }

    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()
        guard !arguments.isEmpty else {
            print("usage: verify_pose_pipeline <image-or-video>...")
            exit(2)
        }

        do {
            let service = PoseDetectionService()
            let classifier = PostureClassifier(calibration: .uncalibrated)
            var classifications: [String: Int] = [:]

            for path in arguments {
                let url = URL(fileURLWithPath: path)
                if url.pathExtension.lowercased() == "mp4" || url.pathExtension.lowercased() == "mov" {
                    let frames = try await VideoPoseProcessor().frames(from: url)
                    var counts: [String: Int] = [:]
                    for frame in frames {
                        let result = describe(classifier.classify(frame))
                        counts[result, default: 0] += 1
                        classifications[result, default: 0] += 1
                    }
                    let firstHalf = frames.filter { $0.timestamp < 2.0 }
                    let secondHalf = frames.filter { $0.timestamp >= 2.0 }
                    print("[VIDEO] \(url.lastPathComponent): frames=\(frames.count) firstHalf=\(firstHalf.count) secondHalf=\(secondHalf.count) classCounts=\(counts)")
                    for frame in frames.prefix(1) + frames.filter({ $0.timestamp >= 2.0 }).prefix(1) {
                        let metrics = classifier.metrics(from: frame)
                        print("  [VIDEO] t=\(String(format: "%.2f", frame.timestamp)) joints=\(frame.joints.count) trunk=\(fmt(metrics.trunkLeanDegrees)) head=\(fmt(metrics.headForwardRatio)) class=\(describe(classifier.classify(frame)))")
                    }
                } else {
                    let frame = try await detectImage(at: url, service: service)
                    let metrics = classifier.metrics(from: frame)
                    let result = describe(classifier.classify(frame))
                    classifications[result, default: 0] += 1
                    print("[IMAGE] \(url.lastPathComponent): joints=\(frame.joints.count) trunk=\(fmt(metrics.trunkLeanDegrees)) head=\(fmt(metrics.headForwardRatio)) class=\(result)")
                }
            }
            print("[SUMMARY] classCounts=\(classifications)")

            // 场景：以标准坐姿真实图片作为校准基准，再验证前倾图片是否被判为异常
            let imagePaths = arguments.filter { !$0.hasSuffix(".mp4") && !$0.hasSuffix(".mov") }
            let standardPath = imagePaths.first { $0.contains("standard") }
            let forwardPath = imagePaths.first { $0.contains("forwardhead") }
            if let standardPath, let forwardPath {
                let standardFrame = try await detectImage(at: URL(fileURLWithPath: standardPath), service: service)
                let forwardFrame = try await detectImage(at: URL(fileURLWithPath: forwardPath), service: service)
                let baseline = classifier.metrics(from: standardFrame)
                let calibration = PostureCalibration(
                    baselineTrunkLeanDegrees: baseline.trunkLeanDegrees,
                    baselineHeadForwardRatio: baseline.headForwardRatio,
                    calibratedAt: Date(),
                    sampleCount: 20
                )
                let calibrated = PostureClassifier(calibration: calibration)
                print("[CALIBRATED] baselineTrunk=\(fmt(calibration.baselineTrunkLeanDegrees)) baselineHead=\(fmt(calibration.baselineHeadForwardRatio)) standardClass=\(describe(calibrated.classify(standardFrame))) forwardClass=\(describe(calibrated.classify(forwardFrame)))")
            }
        } catch {
            print("ERROR: \(error)")
            exit(1)
        }
    }
}
