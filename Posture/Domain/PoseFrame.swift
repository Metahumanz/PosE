import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation

struct SampleBufferBox: @unchecked Sendable {
    let buffer: CMSampleBuffer
}

// CVPixelBuffer 通过 PixelBufferBox 与摄像头单帧检测在并发域间只读传递；显式声明其并发安全语义。
extension CVPixelBuffer: @retroactive @unchecked Sendable {}

struct PixelBufferBox: @unchecked Sendable {
    let buffer: CVPixelBuffer
}

/// 与 Vision 解耦的 17+1 个人体关键点名称（与 Vision 的 rawValue 一致）。
enum PoseJointName: String, CaseIterable, Codable, Hashable, Sendable {
    case nose
    case leftEye
    case rightEye
    case leftEar
    case rightEar
    case neck
    case leftShoulder
    case leftElbow
    case leftWrist
    case rightShoulder
    case rightElbow
    case rightWrist
    case root
    case leftHip
    case leftKnee
    case leftAnkle
    case rightHip
    case rightKnee
    case rightAnkle
}

struct DetectedJoint: Equatable, Sendable {
    let name: PoseJointName
    /// 归一化坐标，原点在画面左下角（Vision 约定）。
    let location: CGPoint
    let confidence: Float
}

enum PoseSourceKind: String, Codable, CaseIterable, Sendable {
    case camera
    case demo
    case sceneReplay
    case video
    case image

    var displayName: String {
        switch self {
        case .camera: "摄像头"
        case .demo: "合成骨架（模拟关键点）"
        case .sceneReplay: "场景回放（演示视频）"
        case .video: "录制视频"
        case .image: "真实图片"
        }
    }

    var isSimulated: Bool {
        switch self {
        case .camera, .video, .image: false
        case .demo, .sceneReplay: true
        }
    }
}

/// 单帧姿态输入：由摄像头、视频或演示数据源产生，后续分析只依赖此结构。
struct PoseFrame: Equatable, Sendable {
    /// 相对数据源开始时间的秒数，单调递增。
    let timestamp: TimeInterval
    let joints: [DetectedJoint]
    /// 定向后画面 宽/高
    let imageAspect: CGFloat
    let source: PoseSourceKind

    init(
        timestamp: TimeInterval,
        joints: [DetectedJoint],
        imageAspect: CGFloat = 9.0 / 16.0,
        source: PoseSourceKind
    ) {
        self.timestamp = timestamp
        self.joints = joints
        self.imageAspect = imageAspect
        self.source = source
    }

    func joint(_ name: PoseJointName) -> DetectedJoint? {
        joints.first { $0.name == name }
    }
}
