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

/// 一次分析中实际可评估的指标范围：头颈与躯干分开判断，单侧可用时不会当作全身姿态。
enum PostureEvaluationScope: String, Codable, Equatable, Sendable {
    case headOnly
    case trunkOnly
    case full

    /// 未评估的指标名称；全部指标可用时为 nil。
    var unassessedMetricsName: String? {
        switch self {
        case .headOnly: "躯干"
        case .trunkOnly: "头颈"
        case .full: nil
        }
    }

    var unassessedDescription: String? {
        unassessedMetricsName.map { "未评估：\($0)" }
    }
}

struct PostureMetrics: Codable, Equatable, Sendable {
    var trunkLeanDegrees: Double?
    var headForwardRatio: Double?
    var validJointCount: Int

    static let empty = PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: nil, validJointCount: 0)

    var hasTrunkMetric: Bool { trunkLeanDegrees != nil }
    var hasHeadMetric: Bool { headForwardRatio != nil }

    /// 可用指标范围；两项均不可计算时为 nil（整体数据不足）。
    var evaluationScope: PostureEvaluationScope? {
        switch (hasTrunkMetric, hasHeadMetric) {
        case (true, true): .full
        case (false, true): .headOnly
        case (true, false): .trunkOnly
        case (false, false): nil
        }
    }

    var isPartiallyEvaluated: Bool {
        evaluationScope == .headOnly || evaluationScope == .trunkOnly
    }

    var unassessedMetricsDescription: String? {
        switch evaluationScope {
        case .headOnly: "未评估：躯干"
        case .trunkOnly: "未评估：头颈"
        case .full: nil
        case nil: "未评估：头颈、躯干"
        }
    }
}

enum PostureClassification: Equatable, Sendable {
    case noPerson
    case insufficientData
    case posture(PostureClass, PostureMetrics)

    /// 本次分类实际参与的指标范围；仅姿态分类结果可能返回头颈/躯干/完整。
    var evaluationScope: PostureEvaluationScope? {
        guard case .posture(_, let metrics) = self else { return nil }
        return metrics.evaluationScope
    }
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

    /// 已采集基准的指标范围；用于界面明确标注仅头颈或仅躯干已校准。
    var calibrationScope: PostureEvaluationScope? {
        switch (baselineTrunkLeanDegrees != nil, baselineHeadForwardRatio != nil) {
        case (true, true): .full
        case (false, true): .headOnly
        case (true, false): .trunkOnly
        case (false, false): nil
        }
    }
}

struct PostureThresholds: Equatable, Sendable {
    var minJointConfidence: Float = 0.3
    /// 未校准时使用的绝对阈值（头前倾比阈值依据真实图片样本：标准 0.108 / 前倾 0.216）
    var uncalibratedTrunkLeanDegrees: Double = 20
    var uncalibratedHeadForwardRatio: Double = 0.18
    /// 校准时使用的相对基准增量阈值
    var calibratedTrunkLeanDeltaDegrees: Double = 12
    var calibratedHeadForwardDeltaRatio: Double = 0.08
    /// 髋部不可见时，用肩宽估算躯干长度的通用人体比例；现有完整人体场景的躯干/肩宽中位数约 1.31–1.40。
    var fallbackTorsoToShoulderWidthRatio: Double = 1.35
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
        let head = headPoint(byName)

        // 躯干指标必须同时有肩部与髋部中点；头颈指标只依赖肩部与可靠头点。
        if let shoulders, let hips {
            let dx = (Double(shoulders.x) - Double(hips.x)) * aspect
            let dy = Double(shoulders.y) - Double(hips.y)
            if abs(dy) > 0.0001 {
                let rawDegrees = abs(atan2(dx, dy) * 180 / .pi)
                trunkLeanDegrees = min(rawDegrees, 180 - rawDegrees)
            }
            // 完整人体可见时保持原有归一化：以肩-髋躯干长度衡量头部前移。
            let torsoLength = (dx * dx + dy * dy).squareRoot()
            if torsoLength > 0.02, let head, isValidHeadGeometry(head: head, shoulders: shoulders) {
                let headOffset = abs(Double(head.x) - Double(shoulders.x)) * aspect
                headForwardRatio = headOffset / torsoLength
            }
        } else if let shoulders, let head,
                  let leftShoulder = byName[.leftShoulder]?.location,
                  let rightShoulder = byName[.rightShoulder]?.location {
            // 髋部遮挡或置信度不足时，仅在肩部与头部均可靠且头点位于肩上方时，
            // 以肩宽按通用人体比例估算躯干尺度，独立评估头颈前倾。
            let shoulderDx = (Double(rightShoulder.x) - Double(leftShoulder.x)) * aspect
            let shoulderDy = Double(rightShoulder.y) - Double(leftShoulder.y)
            let shoulderWidth = (shoulderDx * shoulderDx + shoulderDy * shoulderDy).squareRoot()
            let fallbackTorsoLength = shoulderWidth * thresholds.fallbackTorsoToShoulderWidthRatio
            if fallbackTorsoLength > 0.02, isValidHeadGeometry(head: head, shoulders: shoulders) {
                let headOffset = abs(Double(head.x) - Double(shoulders.x)) * aspect
                headForwardRatio = headOffset / fallbackTorsoLength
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

    /// 完整人体与局部人体分支共用的头点几何有效性检查：头点必须可靠且位于肩部中点上方。
    private func isValidHeadGeometry(head: CGPoint?, shoulders: CGPoint) -> Bool {
        guard let head else { return false }
        return Double(head.y) > Double(shoulders.y)
    }

    private func headPoint(_ byName: [PoseJointName: DetectedJoint]) -> CGPoint? {
        let ears = midpoint(byName[.leftEar]?.location, byName[.rightEar]?.location)
        if let ears { return ears }
        if let leftEar = byName[.leftEar]?.location { return leftEar }
        if let rightEar = byName[.rightEar]?.location { return rightEar }
        return byName[.nose]?.location
    }
}
