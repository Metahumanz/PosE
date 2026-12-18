import CoreGraphics
import Foundation

enum DemoScenario: String, CaseIterable, Identifiable, Sendable {
    case auto
    case standard
    case forwardHead
    case trunkLean
    case noPerson

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "自动循环"
        case .standard: "标准坐姿"
        case .forwardHead: "颈部前倾"
        case .trunkLean: "躯干倾斜"
        case .noPerson: "无人"
        }
    }
}

/// 可重复的模拟人体关键点序列工厂（仅用于演示与自动化测试，不冒充真实识别）。
enum DemoPoseFactory {
    static let imageAspect: CGFloat = 9.0 / 16.0

    /// 自动演示时间表（秒）：标准 → 颈部前倾 → 标准 → 躯干倾斜 → 标准 → 无人，循环
    private static let autoSchedule: [(DemoScenario, TimeInterval)] = [
        (.standard, 6),
        (.forwardHead, 12),
        (.standard, 5),
        (.trunkLean, 12),
        (.standard, 5),
        (.noPerson, 3)
    ]

    static let autoCycleDuration: TimeInterval = autoSchedule.reduce(0) { $0 + $1.1 }

    static func resolvedScenario(for scenario: DemoScenario, elapsed: TimeInterval) -> DemoScenario {
        guard scenario == .auto else { return scenario }
        let t = elapsed.truncatingRemainder(dividingBy: autoCycleDuration)
        var accumulated: TimeInterval = 0
        for (item, duration) in autoSchedule {
            accumulated += duration
            if t < accumulated { return item }
        }
        return .standard
    }

    static func frame(scenario: DemoScenario, elapsed: TimeInterval, tick: Int) -> PoseFrame {
        let resolved = resolvedScenario(for: scenario, elapsed: elapsed)
        guard resolved != .noPerson else {
            return PoseFrame(timestamp: elapsed, joints: [], imageAspect: imageAspect, source: .demo)
        }

        var points = baseJoints()
        let dx: CGFloat
        switch resolved {
        case .standard, .noPerson, .auto:
            dx = 0
        case .forwardHead:
            dx = 0.16
        case .trunkLean:
            dx = 0.20
        }

        if resolved == .forwardHead {
            for name in [PoseJointName.nose, .leftEye, .rightEye, .leftEar, .rightEar] {
                points[name]?.x += dx
            }
        } else if resolved == .trunkLean {
            for name in [
                PoseJointName.neck, .leftShoulder, .rightShoulder,
                .leftElbow, .rightElbow, .leftWrist, .rightWrist,
                .nose, .leftEye, .rightEye, .leftEar, .rightEar
            ] {
                points[name]?.x += dx
            }
        }

        // 轻微确定性抖动，避免画面完全静止；幅度远小于阈值，不影响分类
        let jitter = CGFloat(sin(Double(tick) * 0.7)) * 0.0025
        let joints: [DetectedJoint] = PoseJointName.allCases.compactMap { name in
            guard let point = points[name] else { return nil }
            return DetectedJoint(
                name: name,
                location: CGPoint(x: point.x + jitter, y: point.y),
                confidence: 0.92
            )
        }
        return PoseFrame(timestamp: elapsed, joints: joints, imageAspect: imageAspect, source: .demo)
    }

    private static func baseJoints() -> [PoseJointName: CGPoint] {
        [
            .nose: CGPoint(x: 0.50, y: 0.86),
            .leftEye: CGPoint(x: 0.49, y: 0.875),
            .rightEye: CGPoint(x: 0.51, y: 0.875),
            .leftEar: CGPoint(x: 0.475, y: 0.86),
            .rightEar: CGPoint(x: 0.525, y: 0.86),
            .neck: CGPoint(x: 0.50, y: 0.80),
            .leftShoulder: CGPoint(x: 0.43, y: 0.72),
            .rightShoulder: CGPoint(x: 0.57, y: 0.72),
            .leftElbow: CGPoint(x: 0.40, y: 0.58),
            .rightElbow: CGPoint(x: 0.60, y: 0.58),
            .leftWrist: CGPoint(x: 0.42, y: 0.46),
            .rightWrist: CGPoint(x: 0.58, y: 0.46),
            .root: CGPoint(x: 0.50, y: 0.52),
            .leftHip: CGPoint(x: 0.45, y: 0.50),
            .rightHip: CGPoint(x: 0.55, y: 0.50),
            .leftKnee: CGPoint(x: 0.44, y: 0.32),
            .rightKnee: CGPoint(x: 0.56, y: 0.32),
            .leftAnkle: CGPoint(x: 0.44, y: 0.12),
            .rightAnkle: CGPoint(x: 0.56, y: 0.12)
        ]
    }
}
