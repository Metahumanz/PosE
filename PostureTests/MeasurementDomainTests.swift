import Foundation
import Testing
import simd
@testable import Posture

@Suite("MeasurementDomain")
struct MeasurementDomainTests {
    @Test("测量项目覆盖五类且点数与计算轴正确")
    func itemDefinitions() {
        #expect(MeasureItem.allCases.count == 5)
        #expect(MeasureItem.groundReference.requiredPoints == 1)
        #expect(MeasureItem.groundReference.axis == .none)
        #expect(MeasureItem.deskHeight.requiredPoints == 2)
        #expect(MeasureItem.deskHeight.axis == .vertical)
        #expect(MeasureItem.chairHeight.axis == .vertical)
        #expect(MeasureItem.monitorHeightFromDesk.axis == .vertical)
        #expect(MeasureItem.sittingToMonitorDistance.axis == .horizontal)
    }

    @Test("竖直高度取 Y 差值，水平距离忽略 Y")
    func calculator() {
        let ground = SIMD3<Float>(0.8, 0, 0.2)
        let desk = SIMD3<Float>(0.6, 0.74, 0.5)
        let deskHeight = MeasurementCalculator.value(for: .deskHeight, from: ground, to: desk) ?? 0
        #expect(abs(deskHeight - 0.74) < 0.0001)

        let sitting = SIMD3<Float>(0.1, 1.10, 0.0)
        let monitor = SIMD3<Float>(0.85, 0.5, 0.3)
        let distance = MeasurementCalculator.value(for: .sittingToMonitorDistance, from: sitting, to: monitor) ?? 0
        let expected = (0.75 * 0.75 + 0.30 * 0.30).squareRoot()
        #expect(abs(distance - expected) < 0.0001)
        #expect(MeasurementCalculator.value(for: .groundReference, from: ground, to: desk) == nil)
    }

    @Test("模拟空间四类双点测量得到预期数值")
    func simulatedSpaceValues() {
        let cases: [(MeasureItem, SIMD3<Float>, SIMD3<Float>, Double)] = [
            (.deskHeight, SimulatedSpace.ground.position, SimulatedSpace.desk.position, 0.74),
            (.chairHeight, SimulatedSpace.ground.position, SimulatedSpace.chair.position, 0.45),
            (.monitorHeightFromDesk, SimulatedSpace.desk.position, SimulatedSpace.monitor.position, 0.31),
            (.sittingToMonitorDistance, SimulatedSpace.sitting.position, SimulatedSpace.monitor.position, 0.75)
        ]
        for (item, start, end, expected) in cases {
            var session = MeasurementSessionState()
            session.select(item)
            #expect(session.addPoint(start) == nil)
            let outcome = session.addPoint(end)
            #expect(outcome?.item == item)
            let value = outcome?.valueMeters ?? -1
            #expect(abs(value - expected) < 0.0001)
        }
    }

    @Test("地面基准点单点完成且无数值")
    func groundReference() {
        var session = MeasurementSessionState()
        session.select(.groundReference)
        let outcome = session.addPoint(SimulatedSpace.ground.position)
        #expect(outcome?.item == .groundReference)
        #expect(outcome?.valueMeters == nil)
        #expect(outcome?.end == nil)
        #expect(session.isComplete)
    }

    @Test("重测保留项目，取消清空项目，完成后再次点击自动重新开始")
    func sessionLifecycle() {
        var session = MeasurementSessionState()
        session.select(.deskHeight)
        _ = session.addPoint(SimulatedSpace.ground.position)
        #expect(session.canRetry)
        session.retry()
        #expect(session.item == .deskHeight)
        #expect(session.points.isEmpty)
        #expect(session.outcome == nil)

        _ = session.addPoint(SimulatedSpace.ground.position)
        let first = session.addPoint(SimulatedSpace.desk.position)
        #expect(first != nil)

        _ = session.addPoint(SimulatedSpace.chair.position)
        #expect(session.points.count == 1)
        #expect(session.outcome == nil)

        session.cancel()
        #expect(session.item == nil)
        #expect(session.points.isEmpty)
        #expect(session.outcome == nil)
    }

    @Test("照片模拟空间测点均带照片内有效锚点")
    func photoAnchorsValid() {
        #expect(SimulatedSpace.points.count == 5)
        for point in SimulatedSpace.points {
            #expect((0.0...1.0).contains(point.photoAnchor.x))
            #expect((0.0...1.0).contains(point.photoAnchor.y))
            #expect(SimulatedSpace.point(at: point.position)?.id == point.id)
        }
        #expect(SimulatedSpace.photoAspect > 0)
    }

    @Test("格式化厘米值")
    func formatting() {
        #expect(MeasurementCalculator.formattedCentimeters(0.74) == "74.0 厘米")
        #expect(MeasurementCalculator.formattedCentimeters(0.31) == "31.0 厘米")
        #expect(MeasurementCalculator.formattedCentimeters(nil) == "—")
    }
}
