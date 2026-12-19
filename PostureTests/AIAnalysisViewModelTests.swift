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

    @Test("生成过程中切换真实/模拟来源，过期报告不进入新上下文")
    func staleReportDiscardedOnOriginSwitch() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now, origin: .real, standardSeconds: 120,
                    suspectSeconds: 0, confirmedSeconds: 60, noPersonSeconds: 0, reminderCount: 1
                ),
                SessionStatInput(
                    startedAt: Self.utcDate(2026, 12, 15), origin: .simulated, standardSeconds: 300,
                    suspectSeconds: 0, confirmedSeconds: 0, noPersonSeconds: 0, reminderCount: 0
                )
            ],
            measurementInputs: []
        )
        let delayed = DelayedProvider(providerName: "延迟模型")
        let task = Task { await vm.generate(settings: AppSettings.shared, providerOverride: delayed) }
        await delayed.waitUntilStarted()
        #expect(vm.isGenerating)

        vm.origin = .simulated
        #expect(!vm.isGenerating)
        #expect(vm.report == nil)

        delayed.complete(.success(Self.reportContent("模拟报告误入真实")))
        await task.value
        #expect(vm.report == nil)
        #expect(vm.reportOrigin == nil)
        #expect(vm.reportPeriod == nil)
        #expect(vm.errorMessage == nil)
        #expect(!vm.isGenerating)
    }

    @Test("生成过程中切换统计周期，过期报告被丢弃")
    func staleReportDiscardedOnPeriodSwitch() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now, origin: .real, standardSeconds: 120,
                    suspectSeconds: 0, confirmedSeconds: 60, noPersonSeconds: 0, reminderCount: 1
                )
            ],
            measurementInputs: []
        )
        let delayed = DelayedProvider(providerName: "延迟模型")
        let task = Task { await vm.generate(settings: AppSettings.shared, providerOverride: delayed) }
        await delayed.waitUntilStarted()
        vm.period = .last7Days
        delayed.complete(.success(Self.reportContent("今日报告误入近七日")))
        await task.value
        #expect(vm.report == nil)
        #expect(vm.reportOrigin == nil)
        #expect(vm.reportPeriod == nil)
        #expect(vm.errorMessage == nil)
        #expect(!vm.isGenerating)
    }

    @Test("生成过程中记录变化并重新生成，旧请求不能覆盖新请求状态或报告")
    func staleRequestCannotOverrideNewGeneration() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now, origin: .real, standardSeconds: 60,
                    suspectSeconds: 0, confirmedSeconds: 0, noPersonSeconds: 0, reminderCount: 0
                )
            ],
            measurementInputs: []
        )
        let oldProvider = DelayedProvider(providerName: "旧请求")
        let oldTask = Task { await vm.generate(settings: AppSettings.shared, providerOverride: oldProvider) }
        await oldProvider.waitUntilStarted()

        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now, origin: .real, standardSeconds: 180,
                    suspectSeconds: 0, confirmedSeconds: 0, noPersonSeconds: 0, reminderCount: 0
                )
            ],
            measurementInputs: []
        )
        #expect(vm.report == nil)
        #expect(!vm.isGenerating)

        let newProvider = DelayedProvider(providerName: "新请求")
        let newTask = Task { await vm.generate(settings: AppSettings.shared, providerOverride: newProvider) }
        await newProvider.waitUntilStarted()
        #expect(vm.isGenerating)

        oldProvider.complete(.success(Self.reportContent("旧上下文报告")))
        await oldTask.value
        #expect(vm.report == nil)
        #expect(vm.isGenerating)
        #expect(vm.errorMessage == nil)

        newProvider.complete(.success(Self.reportContent("新上下文报告")))
        await newTask.value
        #expect(vm.report?.summary == "新上下文报告")
        #expect(vm.reportProviderName == "新请求")
        #expect(vm.reportOrigin == .real)
        #expect(vm.reportPeriod == .today)
        #expect(!vm.isGenerating)
    }

    @Test("生成过程中切换模型来源，过期错误与生成状态不覆盖当前界面")
    func staleErrorDiscardedOnModelSourceChange() async {
        let vm = makeViewModel()
        let now = Self.utcDate(2026, 12, 19)
        vm.reload(
            postureInputs: [
                SessionStatInput(
                    startedAt: now, origin: .real, standardSeconds: 60,
                    suspectSeconds: 0, confirmedSeconds: 0, noPersonSeconds: 0, reminderCount: 0
                )
            ],
            measurementInputs: []
        )
        let oldProvider = DelayedProvider(providerName: "旧模型")
        let task = Task { await vm.generate(settings: AppSettings.shared, providerOverride: oldProvider) }
        await oldProvider.waitUntilStarted()
        vm.modelSourceDidChange()
        #expect(!vm.isGenerating)

        oldProvider.complete(.failure(StubAnalysisError(message: "旧模型失败")))
        await task.value
        #expect(vm.report == nil)
        #expect(vm.errorMessage == nil)
        #expect(!vm.isGenerating)
    }

    // MARK: - Helpers

    private static func reportContent(_ summary: String) -> AnalysisReportContent {
        AnalysisReportContent(
            summary: summary,
            habitAnalysis: "习惯分析",
            suggestions: ["建议一", "建议二", "建议三"]
        )
    }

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

/// 可控延迟返回的测试 Provider：显式等待请求开始后再切换上下文或恢复结果。
private final class DelayedProvider: AnalysisReportProviding, @unchecked Sendable {
    let providerName: String
    private let lock = NSLock()
    private var continuation: CheckedContinuation<AnalysisReportContent, Error>?
    private var startWaiters: [CheckedContinuation<Void, Never>] = []
    private var started = false

    init(providerName: String) {
        self.providerName = providerName
    }

    func generateReport(context: AnalysisReportContext) async throws -> AnalysisReportContent {
        try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            self.continuation = continuation
            started = true
            let waiters = startWaiters
            startWaiters.removeAll()
            lock.unlock()
            for waiter in waiters {
                waiter.resume()
            }
        }
    }

    func waitUntilStarted() async {
        await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
            lock.lock()
            if started {
                lock.unlock()
                waiter.resume()
            } else {
                startWaiters.append(waiter)
                lock.unlock()
            }
        }
    }

    func complete(_ result: Result<AnalysisReportContent, Error>) {
        lock.lock()
        let continuation = continuation
        self.continuation = nil
        lock.unlock()
        guard let continuation else { return }
        switch result {
        case .success(let content):
            continuation.resume(returning: content)
        case .failure(let error):
            continuation.resume(throwing: error)
        }
    }
}
