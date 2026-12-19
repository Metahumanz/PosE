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

    @Test("全部有效指标均无法计算时才判定为 insufficientData")
    func insufficientData() {
        // 有肩部与头点：头颈指标可独立计算，不再整体判为数据不足。
        let headOnly = makeFrame(headMidX: 0.53, shoulderHalfWidth: 0.14, includeHips: false)
        #expect(classifier.classify(headOnly).evaluationScope == .headOnly)

        // 肩部缺失：躯干与头颈均无法计算，即使存在耳朵与鼻子也属于整体数据不足。
        let noShoulders = PoseFrame(
            timestamp: 0,
            joints: [
                joint(.leftEar, 0.45, 0.86),
                joint(.rightEar, 0.55, 0.86),
                joint(.nose, 0.5, 0.85)
            ],
            source: .demo
        )
        #expect(classifier.metrics(from: noShoulders).evaluationScope == nil)
        #expect(classifier.classify(noShoulders) == .insufficientData)

        // 仅单侧肩部高置信：无法得到肩中点，头部与髋部也不足以形成任何指标。
        let oneShoulder = PoseFrame(
            timestamp: 0,
            joints: [
                DetectedJoint(name: .leftShoulder, location: CGPoint(x: 0.4, y: 0.72), confidence: 0.15),
                DetectedJoint(name: .rightShoulder, location: CGPoint(x: 0.6, y: 0.72), confidence: 0.9),
                joint(.leftEar, 0.45, 0.86),
                joint(.nose, 0.5, 0.85)
            ],
            source: .demo
        )
        #expect(classifier.metrics(from: oneShoulder).evaluationScope == nil)
        #expect(classifier.classify(oneShoulder) == .insufficientData)
    }

    @Test("髋部遮挡或低置信度时，仅头颈指标可用并正常评估")
    func hipOccludedHeadOnlyStandard() {
        let outOfFrame = makeFrame(headMidX: 0.53, shoulderHalfWidth: 0.14, includeHips: false)
        let lowConfidenceHips = makeFrame(
            headMidX: 0.53,
            shoulderHalfWidth: 0.14,
            includeHips: true,
            hipConfidence: 0.29
        )
        for frame in [outOfFrame, lowConfidenceHips] {
            let metrics = classifier.metrics(from: frame)
            #expect(metrics.trunkLeanDegrees == nil)
            #expect(metrics.headForwardRatio != nil)
            #expect(metrics.evaluationScope == .headOnly)
            #expect(metrics.isPartiallyEvaluated)
            // 肩宽 0.28 × 0.5625 = 0.1575；按 1.35 估算躯干尺度 0.212625，头偏移 0.016875 → 约 0.079。
            #expect(abs((metrics.headForwardRatio ?? 0) - 0.0794) < 0.006)
            let classification = classifier.classify(frame)
            guard case .posture(.standard, let classifiedMetrics) = classification else {
                Issue.record("髋部遮挡时正常头颈姿态应得到局部姿态评估")
                return
            }
            #expect(classifiedMetrics.evaluationScope == .headOnly)
            #expect(classification.evaluationScope == .headOnly)
        }
    }

    @Test("髋部遮挡时头颈前倾仍可独立判定")
    func hipOccludedHeadOnlyForward() {
        let frame = makeFrame(headMidX: 0.60, shoulderHalfWidth: 0.14, includeHips: false)
        let metrics = classifier.metrics(from: frame)
        #expect(metrics.trunkLeanDegrees == nil)
        #expect((metrics.headForwardRatio ?? 0) > 0.18)
        #expect(metrics.evaluationScope == .headOnly)
        guard case .posture(.forwardHead, let classifiedMetrics) = classifier.classify(frame) else {
            Issue.record("髋部遮挡时头前倾应可独立判为颈部前倾")
            return
        }
        #expect(classifiedMetrics.trunkLeanDegrees == nil)
    }

    @Test("髋部遮挡时仅单侧耳高置信也可评估头颈")
    func hipOccludedSingleEarFallback() {
        let frame = PoseFrame(
            timestamp: 0,
            joints: [
                DetectedJoint(name: .leftEar, location: CGPoint(x: 0.50, y: 0.86), confidence: 0.8),
                DetectedJoint(name: .rightEar, location: CGPoint(x: 0.53, y: 0.86), confidence: 0.1),
                DetectedJoint(name: .nose, location: CGPoint(x: 0.52, y: 0.84), confidence: 0.1),
                joint(.leftShoulder, 0.36, 0.72),
                joint(.rightShoulder, 0.64, 0.72),
                DetectedJoint(name: .leftHip, location: CGPoint(x: 0.45, y: 0.50), confidence: 0.1),
                DetectedJoint(name: .rightHip, location: CGPoint(x: 0.55, y: 0.50), confidence: 0.1)
            ],
            imageAspect: 9.0 / 16.0,
            source: .demo
        )
        let metrics = classifier.metrics(from: frame)
        #expect(metrics.trunkLeanDegrees == nil)
        #expect(metrics.headForwardRatio != nil)
        #expect(metrics.evaluationScope == .headOnly)
        #expect(classifier.classify(frame).evaluationScope == .headOnly)
    }

    @Test("头部关键点低置信度时保留躯干评估，不进入整体数据不足")
    func trunkOnlyWhenHeadUnavailable() {
        let frame = makeFrame(shoulderMidX: 0.5, headConfidence: 0.1)
        let metrics = classifier.metrics(from: frame)
        #expect(metrics.trunkLeanDegrees != nil)
        #expect(metrics.headForwardRatio == nil)
        #expect(metrics.evaluationScope == .trunkOnly)
        let classification = classifier.classify(frame)
        guard case .posture(.standard, _) = classification else {
            Issue.record("头部低置信度时仍应评估躯干")
            return
        }
        #expect(classification.evaluationScope == .trunkOnly)

        let leaning = makeFrame(shoulderMidX: 0.66, headConfidence: 0.1)
        let leanMetrics = classifier.metrics(from: leaning)
        #expect((leanMetrics.trunkLeanDegrees ?? 0) > 20)
        #expect(leanMetrics.headForwardRatio == nil)
        guard case .posture(.trunkLean, _) = classifier.classify(leaning) else {
            Issue.record("头部不可见时躯干倾斜仍应被识别")
            return
        }
    }

    @Test("头点几何位置不适用时不伪造头颈指标")
    func headBelowShouldersIsNotEvaluated() {
        let frame = makeFrame(shoulderHalfWidth: 0.14, includeHips: false, headY: 0.60)
        let metrics = classifier.metrics(from: frame)
        #expect(metrics.trunkLeanDegrees == nil)
        #expect(metrics.headForwardRatio == nil)
        #expect(metrics.evaluationScope == nil)
        #expect(classifier.classify(frame) == .insufficientData)

        // 完整人体分支使用同一头点几何有效性检查：头点低于肩部时不计算头颈指标，但保留躯干评估。
        let fullBodyBadHead = makeFrame(shoulderHalfWidth: 0.14, includeHips: true, headY: 0.60)
        let fullMetrics = classifier.metrics(from: fullBodyBadHead)
        #expect(fullMetrics.trunkLeanDegrees != nil)
        #expect(fullMetrics.headForwardRatio == nil)
        #expect(fullMetrics.evaluationScope == .trunkOnly)
        #expect(classifier.classify(fullBodyBadHead).evaluationScope == .trunkOnly)
    }

    @Test("仅头颈校准基准可用于局部头颈相对阈值")
    func calibratedHeadOnlyThreshold() {
        let calibration = PostureCalibration(
            baselineTrunkLeanDegrees: nil,
            baselineHeadForwardRatio: 0.05,
            calibratedAt: Date(timeIntervalSince1970: 0),
            sampleCount: 20
        )
        #expect(calibration.calibrationScope == .headOnly)
        let calibrated = PostureClassifier(calibration: calibration)

        let slight = makeFrame(headMidX: 0.53, shoulderHalfWidth: 0.14, includeHips: false)
        guard case .posture(.standard, _) = calibrated.classify(slight) else {
            Issue.record("局部校准后增量低于阈值应判为标准")
            return
        }

        let forward = makeFrame(headMidX: 0.58, shoulderHalfWidth: 0.14, includeHips: false)
        guard case .posture(.forwardHead, _) = calibrated.classify(forward) else {
            Issue.record("局部校准后头前倾超过增量阈值应判为颈部前倾")
            return
        }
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
        #expect(mildMetrics.evaluationScope == .full)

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
        shoulderHalfWidth: CGFloat = 0.07,
        includeHips: Bool = true,
        hipConfidence: Float = 0.9,
        headConfidence: Float = 0.9,
        headY: CGFloat = 0.86,
        time: TimeInterval = 0
    ) -> PoseFrame {
        let headX = headMidX ?? shoulderMidX
        var joints: [DetectedJoint] = [
            DetectedJoint(name: .leftEar, location: CGPoint(x: headX - 0.025, y: headY), confidence: headConfidence),
            DetectedJoint(name: .rightEar, location: CGPoint(x: headX + 0.025, y: headY), confidence: headConfidence),
            DetectedJoint(name: .nose, location: CGPoint(x: headX, y: headY), confidence: headConfidence),
            joint(.leftShoulder, shoulderMidX - shoulderHalfWidth, 0.72),
            joint(.rightShoulder, shoulderMidX + shoulderHalfWidth, 0.72)
        ]
        if includeHips {
            joints.append(DetectedJoint(name: .leftHip, location: CGPoint(x: hipMidX - 0.05, y: 0.50), confidence: hipConfidence))
            joints.append(DetectedJoint(name: .rightHip, location: CGPoint(x: hipMidX + 0.05, y: 0.50), confidence: hipConfidence))
            joints.append(DetectedJoint(name: .leftKnee, location: CGPoint(x: hipMidX - 0.05, y: 0.32), confidence: 0.9))
            joints.append(DetectedJoint(name: .rightKnee, location: CGPoint(x: hipMidX + 0.05, y: 0.32), confidence: 0.9))
        }
        return PoseFrame(
            timestamp: time,
            joints: joints,
            imageAspect: 9.0 / 16.0,
            source: .demo
        )
    }

    private func joint(_ name: PoseJointName, _ x: CGFloat, _ y: CGFloat) -> DetectedJoint {
        DetectedJoint(name: name, location: CGPoint(x: x, y: y), confidence: 0.9)
    }
}
