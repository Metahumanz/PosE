import Foundation
import SwiftData
import Testing
import simd
@testable import Posture

@Suite("EnvironmentMeasureFlow")
@MainActor
struct EnvironmentMeasureFlowTests {
    @Test("模拟空间完整流程：测量、保存、查询与重测")
    func simulatedFlow() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let model = EnvironmentMeasureViewModel()
        #if targetEnvironment(simulator)
        #expect(model.mode == .simulated)
        #endif

        model.selectItem(.sittingToMonitorDistance)
        model.addPoint(SimulatedSpace.sitting.position)
        #expect(model.outcome == nil)
        #expect(model.points.count == 1)
        model.addPoint(SimulatedSpace.monitor.position)
        #expect(model.outcome?.valueMeters != nil)
        #expect(abs((model.outcome?.valueMeters ?? 0) - 0.75) < 0.0001)
        #expect(!model.isSaved)

        model.save(modelContext: context)
        #expect(model.isSaved)
        #expect(model.savedMessage != nil)

        let records = try context.fetch(FetchDescriptor<MeasurementRecord>())
        #expect(records.count == 1)
        let record = try #require(records.first)
        #expect(record.item == .sittingToMonitorDistance)
        #expect(record.source == .simulated)
        #expect(abs((record.valueMeters ?? 0) - 0.75) < 0.0001)
        #expect(record.startPoint == SimulatedSpace.sitting.position)
        #expect(record.endPoint == SimulatedSpace.monitor.position)
        #expect(record.formattedValue == "75.0 厘米")

        // 重复保存不产生重复记录
        model.save(modelContext: context)
        let afterDuplicateSave = try context.fetch(FetchDescriptor<MeasurementRecord>())
        #expect(afterDuplicateSave.count == 1)

        // 完成后再次点击：自动开始新测量
        model.addPoint(SimulatedSpace.ground.position)
        #expect(model.points.count == 1)
        #expect(model.outcome == nil)
        #expect(!model.isSaved)

        model.cancel()
        #expect(model.selectedItem == nil)
        #expect(model.points.isEmpty)
        #expect(model.outcome == nil)

        // 重测保留项目、清空点位，再次测量并保存第二条记录
        model.selectItem(.deskHeight)
        model.addPoint(SimulatedSpace.ground.position)
        model.addPoint(SimulatedSpace.desk.position)
        #expect(abs((model.outcome?.valueMeters ?? 0) - 0.74) < 0.0001)
        model.retry()
        #expect(model.selectedItem == .deskHeight)
        #expect(model.points.isEmpty)
        #expect(model.outcome == nil)

        model.addPoint(SimulatedSpace.ground.position)
        model.addPoint(SimulatedSpace.desk.position)
        model.save(modelContext: context)
        let allRecords = try context.fetch(FetchDescriptor<MeasurementRecord>())
        #expect(allRecords.count == 2)
        #expect(allRecords.filter { $0.item == .deskHeight }.count == 1)
    }

    @Test("地面基准点保存为无数值记录")
    func groundReferenceSave() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let model = EnvironmentMeasureViewModel()

        model.selectItem(.groundReference)
        model.addPoint(SimulatedSpace.ground.position)
        #expect(model.outcome != nil)
        model.save(modelContext: context)

        let records = try context.fetch(FetchDescriptor<MeasurementRecord>())
        let record = try #require(records.first)
        #expect(record.item == .groundReference)
        #expect(record.valueMeters == nil)
        #expect(record.endPoint == nil)
        #expect(record.formattedValue == "—")
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: MeasurementRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
