import CoreGraphics
import Foundation

enum PostureClass: String, Codable, CaseIterable, Sendable {
    case standard
    case forwardHead
    case trunkLean

    var displayName: String {
        switch self {
        case .standard: "标准坐姿"
        case .forwardHead: "颈部前倾"
        case .trunkLean: "躯干倾斜"
        }
    }
}

struct PostureMetrics: Codable, Equatable, Sendable {
    var trunkLeanDegrees: Double?
    var headForwardRatio: Double?
    var validJointCount: Int

    static let empty = PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: nil, validJointCount: 0)
}

enum PostureClassification: Equatable, Sendable {
    case noPerson
    case insufficientData
    case posture(PostureClass, PostureMetrics)
}

/// 个人校准结果；未校准（sampleCount == 0）时 classifier 使用绝对默认阈值。
struct PostureCalibration: Codable, Equatable, Sendable {
    var baselineTrunkLeanDegrees: Double?
    var baselineHeadForwardRatio: Double?
    var calibratedAt: Date
    var sampleCount: Int

    static let uncalibrated = PostureCalibration(
        baselineTrunkLeanDegrees: nil,
        baselineHeadForwardRatio: nil,
        calibratedAt: .distantPast,
        sampleCount: 0
    )

    var isCalibrated: Bool { sampleCount > 0 }
}

struct PostureThresholds: Equatable, Sendable {
    var minJointConfidence: Float = 0.3
    /// 未校准时使用的绝对阈值（头前倾比阈值依据真实图片样本：标准 0.108 / 前倾 0.216）
    var uncalibratedTrunkLeanDegrees: Double = 20
    var uncalibratedHeadForwardRatio: Double = 0.18
    /// 校准时使用的相对基准增量阈值
    var calibratedTrunkLeanDeltaDegrees: Double = 12
    var calibratedHeadForwardDeltaRatio: Double = 0.08
    /// 持续时间去抖（秒）
    var suspectDuration: TimeInterval = 3
    var confirmDuration: TimeInterval = 6
    var recoveryDuration: TimeInterval = 1.5

    static let `default` = PostureThresholds()
}

/// 纯函数姿态分类：只依赖 PoseFrame + 校准 + 阈值，便于独立测试。
struct PostureClassifier: Sendable {
    let calibration: PostureCalibration
    let thresholds: PostureThresholds

    init(calibration: PostureCalibration = .uncalibrated, thresholds: PostureThresholds = .default) {
        self.calibration = calibration
        self.thresholds = thresholds
    }

    func metrics(from frame: PoseFrame) -> PostureMetrics {
        let confident = frame.joints.filter { $0.confidence >= thresholds.minJointConfidence }
        let byName = Dictionary(uniqueKeysWithValues: confident.map { ($0.name, $0) })
        let aspect = Double(frame.imageAspect)

        var trunkLeanDegrees: Double?
        var headForwardRatio: Double?

        let shoulders = midpoint(byName[.leftShoulder]?.location, byName[.rightShoulder]?.location)
        let hips = midpoint(byName[.leftHip]?.location, byName[.rightHip]?.location)

        if let shoulders, let hips {
            let dx = (Double(shoulders.x) - Double(hips.x)) * aspect
            let dy = Double(shoulders.y) - Double(hips.y)
            if abs(dy) > 0.0001 {
                let rawDegrees = abs(atan2(dx, dy) * 180 / .pi)
                trunkLeanDegrees = min(rawDegrees, 180 - rawDegrees)
            }
            let torsoLength = (dx * dx + dy * dy).squareRoot()
            if torsoLength > 0.02, let head = headPoint(byName) {
                let headOffset = abs(Double(head.x) - Double(shoulders.x)) * aspect
                headForwardRatio = headOffset / torsoLength
            }
        }

        return PostureMetrics(
            trunkLeanDegrees: trunkLeanDegrees,
            headForwardRatio: headForwardRatio,
            validJointCount: confident.count
        )
    }

    func classify(_ frame: PoseFrame?) -> PostureClassification {
        guard let frame else { return .noPerson }
        let metrics = metrics(from: frame)
        guard metrics.validJointCount >= 3 else { return .noPerson }
        return classifyWithScores(metrics: metrics)
    }

    private func classifyWithScores(metrics: PostureMetrics) -> PostureClassification {
        var trunkScore = 0.0
        if let trunk = metrics.trunkLeanDegrees {
            let baseline = calibration.isCalibrated ? calibration.baselineTrunkLeanDegrees : nil
            let threshold = baseline == nil ? thresholds.uncalibratedTrunkLeanDegrees : thresholds.calibratedTrunkLeanDeltaDegrees
            let reference = baseline ?? 0
            trunkScore = (trunk - reference) / threshold
        }

        var headScore = 0.0
        if let head = metrics.headForwardRatio {
            let baseline = calibration.isCalibrated ? calibration.baselineHeadForwardRatio : nil
            let threshold = baseline == nil ? thresholds.uncalibratedHeadForwardRatio : thresholds.calibratedHeadForwardDeltaRatio
            let reference = baseline ?? 0
            headScore = (head - reference) / threshold
        }

        switch max(trunkScore, headScore) {
        case ..<1:
            guard metrics.trunkLeanDegrees != nil || metrics.headForwardRatio != nil else {
                return .insufficientData
            }
            return .posture(.standard, metrics)
        default:
            if trunkScore >= headScore {
                return .posture(.trunkLean, metrics)
            }
            return .posture(.forwardHead, metrics)
        }
    }

    private func midpoint(_ a: CGPoint?, _ b: CGPoint?) -> CGPoint? {
        guard let a, let b else { return nil }
        return CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }

    private func headPoint(_ byName: [PoseJointName: DetectedJoint]) -> CGPoint? {
        let ears = midpoint(byName[.leftEar]?.location, byName[.rightEar]?.location)
        if let ears { return ears }
        if let leftEar = byName[.leftEar]?.location { return leftEar }
        if let rightEar = byName[.rightEar]?.location { return rightEar }
        return byName[.nose]?.location
    }
}
