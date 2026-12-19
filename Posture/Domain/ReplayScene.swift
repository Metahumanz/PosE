import CoreGraphics
import Foundation

/// 内置的真实坐姿回放场景：真实视频 + macOS Vision 预处理的关键点时间序列。
/// 场景只描述素材，不包含任何分类结果；分析完全由 iOS 端正式逻辑实时计算。
struct ReplayScene: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let videoResource: String
    let timelineResource: String
}

enum ReplaySceneCatalog {
    static let benchPhone = ReplayScene(
        id: "bench_phone",
        title: "长椅看手机",
        subtitle: "真实连续动作 · macOS Vision 关键点",
        videoResource: "bench_phone",
        timelineResource: "bench_phone.pose"
    )

    static let slouchRecline = ReplayScene(
        id: "slouch_recline",
        title: "瘫坐后仰",
        subtitle: "真实连续动作 · macOS Vision 关键点",
        videoResource: "slouch_recline",
        timelineResource: "slouch_recline.pose"
    )

    /// 真实办公桌使用笔记本素材：髋部全程被桌面遮挡，但头、耳、肩关键点连续可靠。
    static let officeDesk = ReplayScene(
        id: "office_desk",
        title: "办公桌笔记本",
        subtitle: "真实办公场景 · 髋部遮挡时评估头颈",
        videoResource: "office_desk",
        timelineResource: "office_desk.pose"
    )

    static let all: [ReplayScene] = [officeDesk, benchPhone, slouchRecline]

    static var defaultScene: ReplayScene { officeDesk }

    static func scene(id: String) -> ReplayScene? {
        all.first { $0.id == id }
    }
}

/// 预处理产出的场景时间序列文件（仅关键点与真实时间戳，不含分类/状态标签）。
struct ReplaySceneTimeline: Decodable, Equatable, Sendable {
    struct Frame: Decodable, Equatable, Sendable {
        let timestamp: TimeInterval
        let joints: [Joint]
    }

    struct Joint: Decodable, Equatable, Sendable {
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

    /// 转换为 PoseFrame 序列；时间戳保持 JSON 中的真实帧时间，来源标记为场景回放。
    func poseFrames() -> [PoseFrame] {
        let aspect = CGFloat(imageAspect > 0 ? imageAspect : 9.0 / 16.0)
        return frames.map { frame in
            let joints = frame.joints.compactMap { joint -> DetectedJoint? in
                guard let name = PoseJointName(rawValue: joint.name) else { return nil }
                return DetectedJoint(
                    name: name,
                    location: CGPoint(x: joint.x, y: joint.y),
                    confidence: joint.confidence
                )
            }
            return PoseFrame(
                timestamp: frame.timestamp,
                joints: joints,
                imageAspect: aspect,
                source: .sceneReplay
            )
        }
    }
}

enum ReplaySceneError: LocalizedError, Equatable {
    case missingVideo(String)
    case missingTimeline(String)
    case emptyTimeline(String)
    case invalidTimeline(String)

    var errorDescription: String? {
        switch self {
        case .missingVideo(let id): "缺少场景视频资源：\(id)"
        case .missingTimeline(let id): "缺少场景关键点数据：\(id)"
        case .emptyTimeline(let id): "场景关键点数据为空：\(id)"
        case .invalidTimeline(let id): "场景关键点数据无法解析：\(id)"
        }
    }
}

enum ReplaySceneLoader {
    static func timelineURL(for scene: ReplayScene, bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: scene.timelineResource, withExtension: "json")
    }

    static func videoURL(for scene: ReplayScene, bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: scene.videoResource, withExtension: "mp4")
    }

    static func loadTimeline(for scene: ReplayScene, bundle: Bundle = .main) throws -> ReplaySceneTimeline {
        guard let url = timelineURL(for: scene, bundle: bundle) else {
            throw ReplaySceneError.missingTimeline(scene.id)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ReplaySceneError.invalidTimeline(scene.id)
        }
        do {
            let timeline = try JSONDecoder().decode(ReplaySceneTimeline.self, from: data)
            guard !timeline.frames.isEmpty else {
                throw ReplaySceneError.emptyTimeline(scene.id)
            }
            return timeline
        } catch let error as ReplaySceneError {
            throw error
        } catch {
            throw ReplaySceneError.invalidTimeline(scene.id)
        }
    }
}
