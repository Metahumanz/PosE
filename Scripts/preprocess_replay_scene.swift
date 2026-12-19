import AVFoundation
import CoreMedia
import Foundation

// Phase 5B 场景回放预处理（macOS 宿主）：
// 复用生产代码 VideoPoseProcessor / PoseDetectionService（macOS Vision DetectHumanBodyPoseRequest）
// 对真实连续动作视频逐帧检测人体关键点，保留至少一个维度可评估的有效帧
// （肩部+头部用于头颈，或肩部+髋部用于躯干），按约 10 fps 采样输出带真实时间戳的关键点 JSON；
// 不包含任何分类结果或预设姿态标签。
//
// 用法：preprocess_replay_scene <video.mp4> <output.json> <sceneID> <title> <subtitle>

struct SceneEncodingError: Error, CustomStringConvertible {
    let description: String
}

struct ReplaySceneEncoding: Encodable {
    struct Frame: Encodable {
        let timestamp: Double
        let joints: [Joint]
    }
    struct Joint: Encodable {
        let name: String
        let x: Double
        let y: Double
        let confidence: Float
    }
    let id: String
    let title: String
    let subtitle: String
    let videoFile: String
    let duration: Double
    let imageAspect: Double
    let sampleFPS: Double
    let processingNote: String
    let frames: [Frame]
}

@main
struct PreprocessReplayScene {
    static let minConfidence: Float = 0.3
    static let minFrameInterval: TimeInterval = 0.085

    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.count == 5 else {
            print("usage: preprocess_replay_scene <video.mp4> <output.json> <sceneID> <title> <subtitle>")
            exit(2)
        }
        let input = URL(fileURLWithPath: args[0])
        let output = URL(fileURLWithPath: args[1])
        let id = args[2]
        let title = args[3]
        let subtitle = args[4]

        do {
            let processor = VideoPoseProcessor()
            let frames = try await processor.frames(from: input)
            let asset = AVURLAsset(url: input)
            let assetDuration = try await asset.load(.duration)
            let duration = CMTimeGetSeconds(assetDuration)

            var kept: [ReplaySceneEncoding.Frame] = []
            var lastTimestamp = -Double.greatestFiniteMagnitude
            for frame in frames where hasConfidentPostureJoints(frame) {
                guard frame.timestamp - lastTimestamp >= minFrameInterval else { continue }
                lastTimestamp = frame.timestamp
                kept.append(ReplaySceneEncoding.Frame(
                    timestamp: round(frame.timestamp * 1000) / 1000,
                    joints: frame.joints.map { joint in
                        ReplaySceneEncoding.Joint(
                            name: joint.name.rawValue,
                            x: round(Double(joint.location.x) * 10000) / 10000,
                            y: round(Double(joint.location.y) * 10000) / 10000,
                            confidence: round(joint.confidence * 1000) / 1000
                        )
                    }
                ))
            }

            guard let first = kept.first, let last = kept.last else {
                throw SceneEncodingError(description: "没有可用的姿态关键点帧：\(input.lastPathComponent)")
            }

            let document = ReplaySceneEncoding(
                id: id,
                title: title,
                subtitle: subtitle,
                videoFile: input.lastPathComponent,
                duration: round(duration * 1000) / 1000,
                imageAspect: Double(frames[0].imageAspect),
                sampleFPS: 10,
                processingNote: "由 macOS Vision DetectHumanBodyPoseRequest 预处理生成，仅包含时间戳与人体关键点；分类、状态机与提醒均在 iOS 端实时计算。",
                frames: kept
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let data = try encoder.encode(document)
            try FileManager.default.createDirectory(
                at: output.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: output, options: .atomic)

            print("[OK] \(id): detected=\(frames.count) kept=\(kept.count) duration=\(String(format: "%.3f", duration)) first=\(String(format: "%.3f", first.timestamp)) last=\(String(format: "%.3f", last.timestamp)) bytes=\(data.count)")
        } catch {
            print("[ERROR] \(error)")
            exit(1)
        }
    }

    /// 只要肩部与头部（头颈指标）或肩部与髋部（躯干指标）之一可用即保留；不改写任何关键点坐标。
    private static func hasConfidentPostureJoints(_ frame: PoseFrame) -> Bool {
        let confident = Dictionary(
            uniqueKeysWithValues: frame.joints
                .filter { $0.confidence >= minConfidence }
                .map { ($0.name, $0) }
        )
        let hasShoulders = confident[.leftShoulder] != nil && confident[.rightShoulder] != nil
        let hasHips = confident[.leftHip] != nil && confident[.rightHip] != nil
        let hasHead = confident[.leftEar] != nil || confident[.rightEar] != nil || confident[.nose] != nil
        return hasShoulders && (hasHead || hasHips)
    }
}
