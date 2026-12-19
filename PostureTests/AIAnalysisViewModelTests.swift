import Foundation
import Testing
@testable import Posture

@Suite("AIAnalysisViewModel")
@MainActor
struct AIAnalysisViewModelTests {
    @Test("切换来源与周期时重算统计、分离环境摘要并清空旧报告")
    func switchingOriginAndPeriodRecomputes() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        let realSession = SessionStatInput(
            startedAt: now,
            origin: .real,
            standardSeconds: 120,
            suspectSeconds: 0,
            confirmedSeconds: 60,
            noPersonSeconds: 40,
            reminderCount: 1
        )
        let simulatedSession = SessionStatInput(
            startedAt: Self.utcDate(2026, 12, 15),
            origin: .simulated,
            standardSeconds: 300,
            suspectSeconds: 0,
            confirmedSeconds: 0,
            noPersonSeconds: 0,
            reminderCount: 0
        )
        let realMeasurement = MeasurementStatInput(item: .deskHeight, valueMeters: 0.74, createdAt: now, origin: .real)
        let simulatedMeasurement = MeasurementStatInput(
            item: .sittingToMonitorDistance,
            valueMeters: 0.75,
            createdAt: now,
            origin: .simulated
        )

        vm.reload(
            postureInputs: [realSession, simulatedSession],
            measurementInputs: [realMeasurement, simulatedMeasurement]
        )
        #expect(vm.postureStats.sessionCount == 1)
        #expect(vm.postureStats.standardSeconds == 120)
        #expect(vm.environmentSummary.items.map(\.item) == [.deskHeight])
        #expect(vm.postureStats.dailyPoints.count == 1)

        vm.origin = .simulated
        #expect(vm.postureStats.sessionCount == 0)
        #expect(vm.postureStats.standardRatio == nil)
        #expect(vm.environmentSummary.items.map(\.item) == [.sittingToMonitorDistance])
        #expect(vm.report == nil)

        vm.period = .last7Days
        #expect(vm.postureStats.sessionCount == 1)
        #expect(vm.postureStats.standardSeconds == 300)
        #expect(vm.postureStats.dailyPoints.count == 7)
    }

    @Test("手动生成与重新生成分析报告")
    func generateAndRegenerateReport() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now,
                    origin: .real,
                    standardSeconds: 120,
                    suspectSeconds: 0,
                    confirmedSeconds: 60,
                    noPersonSeconds: 30,
                    reminderCount: 1
                )
            ],
            measurementInputs: []
        )

        let first = FakeProvider(
            providerName: "测试模型 A",
            outcome: .success(AnalysisReportContent(summary: "总结一", habitAnalysis: "习惯一", suggestions: ["建议一"]))
        )
        await vm.generate(settings: AppSettings.shared, providerOverride: first)
        #expect(vm.errorMessage == nil)
        #expect(!vm.isGenerating)
        #expect(vm.report?.summary == "总结一")
        #expect(vm.reportProviderName == "测试模型 A")
        #expect(vm.reportOrigin == .real)
        #expect(vm.reportPeriod == .today)
        #expect(vm.reportGeneratedAt == now)

        let second = FakeProvider(
            providerName: "测试模型 B",
            outcome: .success(AnalysisReportContent(summary: "总结二", habitAnalysis: "习惯二", suggestions: ["建议二", "建议三"]))
        )
        await vm.generate(settings: AppSettings.shared, providerOverride: second)
        #expect(vm.report?.summary == "总结二")
        #expect(vm.report?.suggestions == ["建议二", "建议三"])
        #expect(vm.reportProviderName == "测试模型 B")

        // 记录变化后报告清空，避免旧报告与新统计不一致
        vm.reload(postureInputs: [], measurementInputs: [])
        #expect(vm.report == nil)
        #expect(vm.postureStats.hasData == false)
    }

    @Test("无记录时拒绝生成；生成失败时给出错误并恢复状态")
    func generateBlockersAndFailure() async {
        let vm = makeViewModel()
        let emptyBlocker = vm.generateBlocker(settings: AppSettings.shared)
        #expect(emptyBlocker?.contains("暂无") == true)

        await vm.generate(
            settings: AppSettings.shared,
            providerOverride: FakeProvider(
                providerName: "x",
                outcome: .success(AnalysisReportContent(summary: "s", habitAnalysis: "h", suggestions: ["a"]))
            )
        )
        #expect(vm.report == nil)
        #expect(vm.errorMessage?.contains("暂无") == true)

        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now,
                    origin: .real,
                    standardSeconds: 60,
                    suspectSeconds: 0,
                    confirmedSeconds: 0,
                    noPersonSeconds: 0,
                    reminderCount: 0
                )
            ],
            measurementInputs: []
        )
        await vm.generate(
            settings: AppSettings.shared,
            providerOverride: FakeProvider(providerName: "x", outcome: .failure("服务暂不可用"))
        )
        #expect(vm.report == nil)
        #expect(vm.errorMessage?.contains("生成失败") == true)
        #expect(vm.errorMessage?.contains("服务暂不可用") == true)
        #expect(!vm.isGenerating)
    }

    // MARK: - Helpers

    private func makeViewModel() -> AIAnalysisViewModel {
        let now = Self.utcDate(2026, 12, 19)
        return AIAnalysisViewModel(nowProvider: { now }, calendar: Self.makeCalendar())
    }

    private static func makeCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        return calendar
    }

    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        makeCalendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }
}

private struct FakeProvider: AnalysisReportProviding {
    enum Outcome: Sendable {
        case success(AnalysisReportContent)
        case failure(String)
    }

    let providerName: String
    let outcome: Outcome

    func generateReport(context: AnalysisReportContext) async throws -> AnalysisReportContent {
        switch outcome {
        case .success(let content):
            return content
        case .failure(let message):
            throw StubAnalysisError(message: message)
        }
    }
}

private struct StubAnalysisError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
