import CoreGraphics
import Foundation
import Testing
@testable import Posture

@Suite("PostureAnalyzer")
struct PostureAnalyzerTests {
    @Test("没有人体时返回 noPerson")
    func noDetection() {
        let result = PostureAnalyzer.analyze(nil, imageAspect: 9.0 / 16.0)
        #expect(result.state == .noPerson)
        #expect(result.trunkAngleDegrees == nil)
    }

    @Test("肩髋中点连线倾斜超过阈值时判定为躯干倾斜")
    func leaning() {
        let detection = makeDetection(shoulderMidX: 0.9, hipMidX: 0.2)
        let result = PostureAnalyzer.analyze(detection, imageAspect: 0.5625)
        #expect(result.state == .leaning)
        #expect((result.trunkAngleDegrees ?? 0) > 20)
    }

    @Test("肩髋中点竖直对齐时判定为姿态良好")
    func good() {
        let detection = makeDetection(shoulderMidX: 0.5, hipMidX: 0.5)
        let result = PostureAnalyzer.analyze(detection, imageAspect: 0.5625)
        #expect(result.state == .good)
        #expect((result.trunkAngleDegrees ?? 1) < 0.001)
    }

    @Test("关键点缺失时保持检测中")
    func missingJoints() {
        let joints: [DetectedJoint] = [
            DetectedJoint(name: .leftShoulder, location: CGPoint(x: 0.4, y: 0.7), confidence: 0.9),
            DetectedJoint(name: .rightShoulder, location: CGPoint(x: 0.6, y: 0.7), confidence: 0.9)
        ]
        let detection = PoseDetection(joints: joints, confidence: 0.9)
        let result = PostureAnalyzer.analyze(detection, imageAspect: 0.5625)
        #expect(result.state == .detecting)
        #expect(result.trunkAngleDegrees == nil)
    }

    private func makeDetection(shoulderMidX: CGFloat, hipMidX: CGFloat) -> PoseDetection {
        let joints: [DetectedJoint] = [
            DetectedJoint(name: .leftShoulder, location: CGPoint(x: shoulderMidX - 0.05, y: 0.7), confidence: 0.9),
            DetectedJoint(name: .rightShoulder, location: CGPoint(x: shoulderMidX + 0.05, y: 0.7), confidence: 0.9),
            DetectedJoint(name: .leftHip, location: CGPoint(x: hipMidX - 0.05, y: 0.4), confidence: 0.9),
            DetectedJoint(name: .rightHip, location: CGPoint(x: hipMidX + 0.05, y: 0.4), confidence: 0.9)
        ]
        return PoseDetection(joints: joints, confidence: 0.9)
    }
}
