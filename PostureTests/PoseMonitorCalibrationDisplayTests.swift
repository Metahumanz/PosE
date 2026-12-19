import CoreGraphics
import Foundation
import Testing
@testable import Posture

@Suite("PoseMonitorCalibration")
@MainActor
struct PoseMonitorCalibrationDisplayTests {
    @Test("校准完成当帧直接进入姿态状态，不短暂显示未检测到人体")
    func calibrationCompletionDoesNotShowNoPerson() {
        let settings = AppSettings.shared
        let oldCalibration = settings.calibration
        let oldContextID = SharedDefaults.calibrationContextID
        let oldSnapshot = settings.latestSnapshot
        defer {
            if oldCalibration.isCalibrated {
                settings.setCalibration(oldCalibration)
            } else {
                settings.clearCalibration()
            }
            SharedDefaults.calibrationContextID = oldContextID
            settings.restoreLatestSnapshot(oldSnapshot)
        }
        settings.clearCalibration()

        let model = PoseMonitorViewModel(settings: settings)
        model.toggleCalibration()
        #expect(model.isCalibrating)

        for index in 0..<20 {
            let frame = makeHeadOnlyFrame(timestamp: Double(index) * 0.1)
            model.handle(frame)
            if index < 19 {
                #expect(model.isCalibrating)
            }
        }

        #expect(!model.isCalibrating)
        #expect(settings.calibration.isCalibrated)
        #expect(settings.calibration.baselineHeadForwardRatio != nil)
        #expect(model.state == .partialNormal(.headOnly))
        #expect(model.state != .noPerson)
        #expect(model.metrics.evaluationScope == .headOnly)

        // 取消校准同样不应显示“未检测到人体”，回到检测中等待下一帧。
        model.toggleCalibration()
        #expect(model.isCalibrating)
        model.toggleCalibration()
        #expect(!model.isCalibrating)
        #expect(model.state == .detecting)
    }

    private func makeHeadOnlyFrame(timestamp: TimeInterval) -> PoseFrame {
        func joint(_ name: PoseJointName, _ x: CGFloat, _ y: CGFloat) -> DetectedJoint {
            DetectedJoint(name: name, location: CGPoint(x: x, y: y), confidence: 0.9)
        }
        return PoseFrame(
            timestamp: timestamp,
            joints: [
                joint(.leftEar, 0.505, 0.86),
                joint(.rightEar, 0.555, 0.86),
                joint(.nose, 0.53, 0.85),
                joint(.leftShoulder, 0.36, 0.72),
                joint(.rightShoulder, 0.64, 0.72)
            ],
            imageAspect: 9.0 / 16.0,
            source: .demo
        )
    }
}
