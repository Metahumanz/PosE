import CoreGraphics
import Foundation
import Testing
@testable import Posture

@Suite("PostureClassifier")
struct PostureClassifierTests {
    private let classifier = PostureClassifier(calibration: .uncalibrated)

    @Test("无关键点判定为 noPerson")
    func noPerson() {
        #expect(classifier.classify(nil) == .noPerson)
        let empty = PoseFrame(timestamp: 0, joints: [], source: .demo)
        #expect(classifier.classify(empty) == .noPerson)
    }

    @Test("关键点不足时判定为 insufficientData")
    func insufficientData() {
        let frame = PoseFrame(
            timestamp: 0,
            joints: [
                joint(.leftShoulder, 0.4, 0.7),
                joint(.rightShoulder, 0.6, 0.7),
                joint(.nose, 0.5, 0.86)
            ],
            source: .demo
        )
        #expect(classifier.classify(frame) == .insufficientData)
    }

    @Test("模拟骨架：标准、颈部前倾、躯干倾斜分类正确")
    func demoScenarios() {
        let standard = DemoPoseFactory.frame(scenario: .standard, elapsed: 0, tick: 0)
        let forward = DemoPoseFactory.frame(scenario: .forwardHead, elapsed: 0, tick: 0)
        let lean = DemoPoseFactory.frame(scenario: .trunkLean, elapsed: 0, tick: 0)

        guard case .posture(.standard, let standardMetrics) = classifier.classify(standard) else {
            Issue.record("标准坐姿分类失败")
            return
        }
        #expect((standardMetrics.trunkLeanDegrees ?? 99) < 1)
        #expect((standardMetrics.headForwardRatio ?? 99) < 0.01)

        guard case .posture(.forwardHead, let forwardMetrics) = classifier.classify(forward) else {
            Issue.record("颈部前倾分类失败")
            return
        }
        #expect((forwardMetrics.headForwardRatio ?? 0) > 0.18)
        #expect((forwardMetrics.trunkLeanDegrees ?? 99) < 1)

        guard case .posture(.trunkLean, let leanMetrics) = classifier.classify(lean) else {
            Issue.record("躯干倾斜分类失败")
            return
        }
        #expect((leanMetrics.trunkLeanDegrees ?? 0) > 20)
    }

    @Test("校准后使用相对阈值：基准 5° 时 10° 正常、25° 异常")
    func calibratedTrunkThresholds() {
        let calibration = PostureCalibration(
            baselineTrunkLeanDegrees: 5,
            baselineHeadForwardRatio: 0.05,
            calibratedAt: Date(timeIntervalSince1970: 0),
            sampleCount: 20
        )
        let calibrated = PostureClassifier(calibration: calibration)

        guard case .posture(.standard, let mildMetrics) = calibrated.classify(makeFrame(shoulderMidX: 0.5689)) else {
            Issue.record("相对基准 5° 的轻微偏移不应判为异常")
            return
        }
        let mildAngle = mildMetrics.trunkLeanDegrees ?? 0
        #expect(mildAngle > 9 && mildAngle < 11)

        guard case .posture(.trunkLean, _) = calibrated.classify(makeFrame(shoulderMidX: 0.6824)) else {
            Issue.record("相对基准超过阈值应判为躯干倾斜")
            return
        }
    }

    @Test("校准后头部前倾超过增量阈值才判为异常")
    func calibratedHeadForwardThreshold() {
        let calibration = PostureCalibration(
            baselineTrunkLeanDegrees: 0,
            baselineHeadForwardRatio: 0.05,
            calibratedAt: Date(timeIntervalSince1970: 0),
            sampleCount: 20
        )
        let calibrated = PostureClassifier(calibration: calibration)

        let slight = makeFrame(headMidX: 0.5 + 0.04)
        guard case .posture(.standard, _) = calibrated.classify(slight) else {
            Issue.record("增量低于阈值不应判为异常")
            return
        }

        let forward = makeFrame(headMidX: 0.5 + 0.16)
        guard case .posture(.forwardHead, _) = calibrated.classify(forward) else {
            Issue.record("增量超过阈值应判为颈部前倾")
            return
        }
    }

    // MARK: - Helpers

    private func makeFrame(
        shoulderMidX: CGFloat = 0.5,
        hipMidX: CGFloat = 0.5,
        headMidX: CGFloat? = nil,
        time: TimeInterval = 0
    ) -> PoseFrame {
        let headX = headMidX ?? shoulderMidX
        return PoseFrame(
            timestamp: time,
            joints: [
                joint(.leftEar, headX - 0.025, 0.86),
                joint(.rightEar, headX + 0.025, 0.86),
                joint(.nose, headX, 0.86),
                joint(.leftShoulder, shoulderMidX - 0.07, 0.72),
                joint(.rightShoulder, shoulderMidX + 0.07, 0.72),
                joint(.leftHip, hipMidX - 0.05, 0.50),
                joint(.rightHip, hipMidX + 0.05, 0.50),
                joint(.leftKnee, hipMidX - 0.05, 0.32),
                joint(.rightKnee, hipMidX + 0.05, 0.32)
            ],
            imageAspect: 9.0 / 16.0,
            source: .demo
        )
    }

    private func joint(_ name: PoseJointName, _ x: CGFloat, _ y: CGFloat) -> DetectedJoint {
        DetectedJoint(name: name, location: CGPoint(x: x, y: y), confidence: 0.9)
    }
}
