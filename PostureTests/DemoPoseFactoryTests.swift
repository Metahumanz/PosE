import Foundation
import Testing
@testable import Posture

@Suite("DemoPoseFactory")
struct DemoPoseFactoryTests {
    @Test("自动演示时间表按顺序切换并可循环")
    func autoSchedule() {
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: 0) == .standard)
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: 10) == .forwardHead)
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: 20) == .standard)
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: 30) == .trunkLean)
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: 42) == .noPerson)
        #expect(DemoPoseFactory.resolvedScenario(for: .auto, elapsed: DemoPoseFactory.autoCycleDuration) == .standard)
    }

    @Test("固定场景不随时间切换")
    func fixedScenario() {
        #expect(DemoPoseFactory.resolvedScenario(for: .forwardHead, elapsed: 100) == .forwardHead)
        #expect(DemoPoseFactory.resolvedScenario(for: .noPerson, elapsed: 5) == .noPerson)
    }

    @Test("帧结构带有演示来源标识，无人场景无关键点")
    func frameShape() {
        let empty = DemoPoseFactory.frame(scenario: .noPerson, elapsed: 1, tick: 3)
        #expect(empty.source == .demo)
        #expect(empty.joints.isEmpty)
        #expect(empty.timestamp == 1)

        let standard = DemoPoseFactory.frame(scenario: .standard, elapsed: 1, tick: 3)
        #expect(standard.source == .demo)
        #expect(standard.joints.count == PoseJointName.allCases.count)
        #expect(abs(standard.imageAspect - 0.5625) < 0.0001)
    }

    @Test("同一 tick 产生的序列可重复")
    func deterministic() {
        let a = DemoPoseFactory.frame(scenario: .trunkLean, elapsed: 12.3, tick: 17)
        let b = DemoPoseFactory.frame(scenario: .trunkLean, elapsed: 12.3, tick: 17)
        #expect(a == b)
    }
}
