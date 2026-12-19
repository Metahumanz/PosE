import Foundation
import Observation

@MainActor
@Observable
final class AIAnalysisViewModel {
    var origin: RecordOrigin = .real {
        didSet {
            guard origin != oldValue else { return }
            recompute()
            clearReport()
        }
    }

    var period: AnalysisPeriod = .today {
        didSet {
            guard period != oldValue else { return }
            recompute()
            clearReport()
        }
    }

    private(set) var postureStats: PosturePeriodStats
    private(set) var environmentSummary: EnvironmentSummary
    private(set) var localAvailability: LocalModelAvailability = .unavailable("正在检查端侧模型…")
    private(set) var isGenerating = false
    private(set) var report: AnalysisReportContent?
    private(set) var reportProviderName: String?
    private(set) var reportOrigin: RecordOrigin?
    private(set) var reportPeriod: AnalysisPeriod?
    private(set) var reportGeneratedAt: Date?
    var errorMessage: String?

    @ObservationIgnored private var postureInputs: [SessionStatInput] = []
    @ObservationIgnored private var measurementInputs: [MeasurementStatInput] = []
    @ObservationIgnored private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let providerFactory: @MainActor (AppSettings) -> AnalysisReportProviding

    init(
        nowProvider: @escaping @Sendable () -> Date = { .now },
        calendar: Calendar = .current,
        providerFactory: @escaping @MainActor (AppSettings) -> AnalysisReportProviding = AIAnalysisViewModel.defaultProvider
    ) {
        self.nowProvider = nowProvider
        self.calendar = calendar
        self.providerFactory = providerFactory
        postureStats = PostureStatistics.compute(
            inputs: [],
            origin: .real,
            period: .today,
            now: nowProvider(),
            calendar: calendar
        )
        environmentSummary = EnvironmentSummary(origin: .real, items: [], totalRecordCount: 0)
        refreshLocalAvailability()
    }

    static func defaultProvider(for settings: AppSettings) -> AnalysisReportProviding {
        switch settings.analysisModelSource {
        case .local:
            return LocalFoundationModelProvider()
        case .cloud:
            return OpenAICompatibleProvider(config: settings.cloudConfig)
        }
    }

    func refreshLocalAvailability() {
        localAvailability = LocalModelAvailability.current()
    }

    /// 记录数据变化时刷新（首次进入或新增记录后）；数据未变化时保留当前报告。
    func reload(postureInputs: [SessionStatInput], measurementInputs: [MeasurementStatInput]) {
        refreshLocalAvailability()
        guard postureInputs != self.postureInputs || measurementInputs != self.measurementInputs else { return }
        self.postureInputs = postureInputs
        self.measurementInputs = measurementInputs
        recompute()
        clearReport()
    }

    /// 返回当前无法生成报告的原因；nil 表示可以生成。统计展示不受此影响。
    func generateBlocker(settings: AppSettings) -> String? {
        if isGenerating { return "正在生成分析报告…" }
        guard postureStats.hasData || !environmentSummary.isEmpty else {
            return "当前范围暂无\(origin.title)，请先完成监测或测量，或切换统计范围。"
        }
        switch settings.analysisModelSource {
        case .local:
            if case .unavailable(let reason) = localAvailability {
                return "本地模型不可用：\(reason)。统计与其他功能不受影响，可在“设置”中配置云端模型。"
            }
        case .cloud:
            if let message = settings.cloudConfig.validationMessage {
                return "云端模型未配置：\(message)。请在“设置”中完善云端模型配置。"
            }
        }
        return nil
    }

    /// 手动生成 / 重新生成分析报告。
    func generate(settings: AppSettings = .shared, providerOverride: AnalysisReportProviding? = nil) async {
        guard !isGenerating else { return }
        if providerOverride == nil, let blocker = generateBlocker(settings: settings) {
            errorMessage = blocker
            return
        }
        guard postureStats.hasData || !environmentSummary.isEmpty else {
            errorMessage = "当前范围暂无\(origin.title)，请先完成监测或测量，或切换统计范围。"
            return
        }
        let provider = providerOverride ?? providerFactory(settings)
        await performGenerate(with: provider)
    }

    private func performGenerate(with provider: AnalysisReportProviding) async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let context = AnalysisReportContextBuilder.build(
            posture: postureStats,
            environment: environmentSummary,
            now: nowProvider(),
            calendar: calendar
        )
        do {
            let content = try await provider.generateReport(context: context)
            report = content
            reportProviderName = provider.providerName
            reportOrigin = origin
            reportPeriod = period
            reportGeneratedAt = nowProvider()
        } catch {
            errorMessage = "生成失败：\(error.localizedDescription)"
        }
    }

    private func recompute() {
        let now = nowProvider()
        postureStats = PostureStatistics.compute(
            inputs: postureInputs,
            origin: origin,
            period: period,
            now: now,
            calendar: calendar
        )
        environmentSummary = EnvironmentSummarizer.summarize(inputs: measurementInputs, origin: origin)
    }

    private func clearReport() {
        report = nil
        reportProviderName = nil
        reportOrigin = nil
        reportPeriod = nil
        reportGeneratedAt = nil
        errorMessage = nil
    }
}
