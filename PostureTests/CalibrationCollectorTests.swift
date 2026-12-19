import Foundation
import Testing
@testable import Posture

@Suite("CalibrationCollector")
struct CalibrationCollectorTests {
    @Test("未收集满时不能生成校准")
    func incomplete() {
        var collector = CalibrationCollector(requiredFrames: 3)
        let accepted = collector.add(PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: 0.1, validJointCount: 10))
        #expect(accepted)
        #expect(collector.makeCalibration() == nil)
        #expect(collector.progress.collectedFrames == 1)
        #expect(!collector.progress.isComplete)
    }

    @Test("两项指标均不可计算时拒绝并重置连续性")
    func rejectsInvalidFrames() {
        var collector = CalibrationCollector(requiredFrames: 2)
        let emptyAccepted = collector.add(.empty)
        let trunkOnlyAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: 3, headForwardRatio: nil, validJointCount: 10)
        )
        let invalidOnly = collector.add(
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: nil, validJointCount: 10)
        )
        #expect(!emptyAccepted)
        #expect(trunkOnlyAccepted)
        #expect(!invalidOnly)
        #expect(collector.progress.rejectedFrames == 2)
        #expect(collector.progress.collectedFrames == 0)
        #expect(collector.trunkSamples.isEmpty)
        #expect(collector.headSamples.isEmpty)
        #expect(collector.makeCalibration() == nil)
    }

    @Test("连续样本中断不能完成校准：19 有效 + 1 缺失 + 1 有效不足 20")
    func requiresConsecutiveSamples() {
        var collector = CalibrationCollector(requiredFrames: 20)
        let valid = PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: 0.10, validJointCount: 10)
        for _ in 0..<19 {
            let accepted = collector.add(valid)
            #expect(accepted)
        }
        #expect(!collector.isComplete)
        let missingAccepted = collector.add(.empty)
        #expect(!missingAccepted)
        #expect(collector.progress.collectedFrames == 0)
        let resumedAccepted = collector.add(valid)
        #expect(resumedAccepted)
        #expect(collector.progress.collectedFrames == 1)
        #expect(!collector.isComplete)
        #expect(collector.makeCalibration() == nil)
    }

    @Test("某指标缺失只重置该指标连续采样，另一指标仍可独立完成校准")
    func missingMetricOnlyResetsItsOwnStreak() {
        var collector = CalibrationCollector(requiredFrames: 20)
        let full = PostureMetrics(trunkLeanDegrees: 3, headForwardRatio: 0.12, validJointCount: 10)
        for _ in 0..<19 {
            let accepted = collector.add(full)
            #expect(accepted)
        }
        // 第 20 帧仅头颈可见：躯干连续性重置，头颈连续 20 帧完成校准。
        let headOnlyAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.14, validJointCount: 5)
        )
        #expect(headOnlyAccepted)
        #expect(collector.isComplete)
        let calibration = collector.makeCalibration()
        #expect(calibration?.baselineHeadForwardRatio == 0.12)
        #expect(calibration?.baselineTrunkLeanDegrees == nil)
        #expect(calibration?.calibrationScope == .headOnly)
    }

    @Test("髋部遮挡时仅采集头颈样本即可完成头颈校准")
    func headOnlyCalibration() {
        var collector = CalibrationCollector(requiredFrames: 3)
        let heads: [Double] = [0.10, 0.20, 0.30]
        for head in heads {
            let accepted = collector.add(
                PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: head, validJointCount: 5)
            )
            #expect(accepted)
        }
        #expect(collector.progress.collectedFrames == 3)
        #expect(collector.progress.fraction == 1)
        #expect(collector.isComplete)
        let calibration = collector.makeCalibration(now: Date(timeIntervalSince1970: 456))
        #expect(calibration?.baselineTrunkLeanDegrees == nil)
        #expect(calibration?.baselineHeadForwardRatio == 0.20)
        #expect(calibration?.sampleCount == 3)
        #expect(calibration?.isCalibrated == true)
        #expect(calibration?.calibrationScope == .headOnly)
    }

    @Test("混合可见时各指标独立累计并只为采满的指标写入基准")
    func independentPartialSamples() {
        var collector = CalibrationCollector(requiredFrames: 2)
        let trunkAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: 4, headForwardRatio: nil, validJointCount: 6)
        )
        let firstHeadAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.12, validJointCount: 5)
        )
        #expect(trunkAccepted)
        #expect(firstHeadAccepted)
        #expect(collector.progress.collectedFrames == 1)
        #expect(!collector.isComplete)

        let secondHeadAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.16, validJointCount: 5)
        )
        #expect(secondHeadAccepted)
        #expect(collector.isComplete)
        let calibration = collector.makeCalibration()
        #expect(calibration?.baselineTrunkLeanDegrees == nil)
        #expect(calibration?.baselineHeadForwardRatio == 0.14)
        #expect(calibration?.sampleCount == 2)
        #expect(calibration?.calibrationScope == .headOnly)
    }

    @Test("取中位数生成基准")
    func medianBaseline() {
        var collector = CalibrationCollector(requiredFrames: 4)
        let samples: [(Double, Double)] = [(2, 0.10), (6, 0.30), (4, 0.20), (100, 5.0)]
        for (trunk, head) in samples {
            let accepted = collector.add(
                PostureMetrics(trunkLeanDegrees: trunk, headForwardRatio: head, validJointCount: 10)
            )
            #expect(accepted)
        }
        #expect(collector.progress.isComplete)
        let calibration = collector.makeCalibration(now: Date(timeIntervalSince1970: 123))
        #expect(calibration?.baselineTrunkLeanDegrees == 5)
        #expect(calibration?.baselineHeadForwardRatio == 0.25)
        #expect(calibration?.sampleCount == 4)
        #expect(calibration?.isCalibrated == true)
        #expect(calibration?.calibrationScope == .full)
    }

    @Test("reset 清空样本")
    func reset() {
        var collector = CalibrationCollector(requiredFrames: 1)
        let accepted = collector.add(
            PostureMetrics(trunkLeanDegrees: 3, headForwardRatio: 0.2, validJointCount: 10)
        )
        #expect(accepted)
        #expect(collector.isComplete)
        collector.reset()
        #expect(!collector.isComplete)
        #expect(collector.progress.collectedFrames == 0)
        #expect(collector.makeCalibration() == nil)
    }
}
