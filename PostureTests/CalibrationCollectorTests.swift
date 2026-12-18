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

    @Test("无效帧被拒绝并计数")
    func rejectsInvalidFrames() {
        var collector = CalibrationCollector(requiredFrames: 2)
        let emptyAccepted = collector.add(.empty)
        let headMissingAccepted = collector.add(
            PostureMetrics(trunkLeanDegrees: 3, headForwardRatio: nil, validJointCount: 10)
        )
        #expect(!emptyAccepted)
        #expect(!headMissingAccepted)
        #expect(collector.progress.rejectedFrames == 2)
        #expect(collector.progress.collectedFrames == 0)
        #expect(collector.makeCalibration() == nil)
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
