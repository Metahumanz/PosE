import CoreGraphics
import CoreVideo
import Foundation
import SwiftData
import Testing
@testable import Posture

private struct DetectionFailure: LocalizedError {
    var errorDescription: String? { "检测执行失败" }
}

@Suite("FinalReviewRegression")
@MainActor
struct FinalReviewRegressionTests {
    @Test("摄像头正常无人发出带时间戳的空关键点帧，检测异常不伪造无人帧")
    func cameraNoPersonFrameVersusDetectionError() async {
        guard let buffer = makePixelBuffer(width: 90, height: 160) else {
            Issue.record("无法创建测试像素缓冲")
            return
        }

        let emptyFrame = PoseFrame(
            timestamp: 12.5,
            joints: [],
            imageAspect: 9.0 / 16.0,
            source: .camera
        )
        let normalSource = CameraPoseFrameSource(detector: { _, _ in emptyFrame })
        var normalFrames: [PoseFrame] = []
        var normalErrors: [String] = []
        normalSource.onFrame = { normalFrames.append($0) }
        normalSource.onDetectionError = { normalErrors.append($0) }

        await normalSource.processDetection(
            pixelBuffer: buffer,
            timestamp: 12.5,
            imageAspect: 9.0 / 16.0
        )
        #expect(normalErrors.isEmpty)
        #expect(normalFrames.count == 1)
        #expect(normalFrames[0].timestamp == 12.5)
        #expect(normalFrames[0].joints.isEmpty)
        #expect(normalFrames[0].source == .camera)

        let failingSource = CameraPoseFrameSource(detector: { _, _ in throw DetectionFailure() })
        var failedFrames: [PoseFrame] = []
        var failureMessages: [String] = []
        failingSource.onFrame = { failedFrames.append($0) }
        failingSource.onDetectionError = { failureMessages.append($0) }

        await failingSource.processDetection(
            pixelBuffer: buffer,
            timestamp: 20,
            imageAspect: 9.0 / 16.0
        )
        #expect(failedFrames.isEmpty)
        #expect(failureMessages.count == 1)
        #expect(failureMessages[0].contains("姿态识别执行失败"))
    }

    @Test("前倾一秒、离开十秒、重新入镜不会立即确认持续异常，无人时间不计入有效监测")
    func leaveAndReenterDoesNotCarryAbnormalDuration() throws {
        let container = try ModelContainer(
            for: MonitoringSessionRecord.self, PostureEpisodeRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 8_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)
        recorder.start(source: .camera)

        let classifier = PostureClassifier(calibration: .uncalibrated)
        var machine = PostureStateMachine()
        var events: [PostureEvent] = []

        func feed(_ frame: PoseFrame) {
            let classification = classifier.classify(frame)
            let step = machine.step(classification, at: frame.timestamp)
            recorder.recordFrame(state: step.state, timestamp: frame.timestamp)
            events.append(contentsOf: step.events)
        }

        // 前倾 1 秒（尚未达到 3 秒疑似 / 6 秒确认阈值，状态仍显示正常，但内部已开始记录异常起点）
        for timestamp in [0.0, 0.5, 1.0] {
            feed(forwardFrame(timestamp: timestamp))
        }
        #expect(machine.state == .normal)
        #expect(events.isEmpty)

        // 离开画面 10 秒：摄像头持续发出带实际时间戳、空关键点的无人帧
        for index in 0..<20 {
            let timestamp = 1.5 + Double(index) * 0.5
            let empty = PoseFrame(timestamp: timestamp, joints: [], imageAspect: 9.0 / 16.0, source: .camera)
            #expect(classifier.classify(empty) == .noPerson)
            feed(empty)
            #expect(machine.state == .noPerson)
        }
        #expect(events.isEmpty)

        // 重新入镜：无人帧已清除异常起点，必须重新开始计时，不得立即确认持续异常
        feed(forwardFrame(timestamp: 11.5))
        #expect(machine.state == .normal)
        #expect(events.isEmpty)
        for index in 1..<12 {
            let timestamp = 11.5 + Double(index) * 0.5
            feed(forwardFrame(timestamp: timestamp))
            #expect(machine.state != .confirmed(.forwardHead))
            #expect(events.isEmpty)
        }

        // 再持续前倾至新的 6 秒阈值后才可确认
        feed(forwardFrame(timestamp: 17.5))
        guard case .confirmed(.forwardHead) = machine.state else {
            Issue.record("重新入镜后持续前倾满 6 秒才应确认")
            return
        }

        recorder.finish(at: start.addingTimeInterval(30))
        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        // 无人 10 秒单独计入 noPerson，不计入有效姿态监测时长（标准/疑似/确认）
        #expect(abs(session.noPersonSeconds - 10.0) < 0.0001)
        #expect(session.standardSeconds < 5.0)
        #expect(session.suspectSeconds < 6.0)
        #expect(session.confirmedSeconds < 1.0)
        #expect(session.totalFrames == 36)
    }

    private func forwardFrame(timestamp: TimeInterval) -> PoseFrame {
        func joint(_ name: PoseJointName, _ x: CGFloat, _ y: CGFloat) -> DetectedJoint {
            DetectedJoint(name: name, location: CGPoint(x: x, y: y), confidence: 0.9)
        }
        return PoseFrame(
            timestamp: timestamp,
            joints: [
                joint(.nose, 0.66, 0.82),
                joint(.leftShoulder, 0.42, 0.68),
                joint(.rightShoulder, 0.58, 0.68),
                joint(.leftHip, 0.44, 0.50),
                joint(.rightHip, 0.56, 0.50)
            ],
            imageAspect: 9.0 / 16.0,
            source: .camera
        )
    }

    private func makePixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            nil,
            &buffer
        )
        return status == kCVReturnSuccess ? buffer : nil
    }
}
