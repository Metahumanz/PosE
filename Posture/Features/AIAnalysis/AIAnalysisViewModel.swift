import Foundation
import Observation

@MainActor
@Observable
final class AIAnalysisViewModel {
    var origin: RecordOrigin = .real {
        didSet {
            guard origin != oldValue else { return }
            invalidateActiveGeneration()
            recompute()
            clearReport()
        }
    }

    var period: AnalysisPeriod = .today {
        didSet {
            guard period != oldValue else { return }
            invalidateActiveGeneration()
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
    /// 每次生成请求的版本号；来源/周期/模型/记录变化时递增，使旧异步请求失效。
    @ObservationIgnored private var activeGenerationID = 0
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
        invalidateActiveGeneration()
        self.postureInputs = postureInputs
        self.measurementInputs = measurementInputs
        recompute()
        clearReport()
    }

    /// 模型来源或云端模型配置变化时使旧请求失效并清空旧报告。
    func modelSourceDidChange() {
        invalidateActiveGeneration()
        clearReport()
    }

    /// 返回当前无法生成报告的原因；nil 表示可以生成。统计展示不受此影响。
    func generateBlocker(settings: AppSettings) -> String? {
        if isGenerating { return "正在生成分析报告…" }
        guard postureStats.hasData || !environmentSummary.isEmpty else {
            return "当前范围暂无\(origin.title)，请先完成监测或测量或切换统计范围。"
        }
        switch settings.analysisModelSource {
        case .local:
            if case .unavailable(let reason) = localAvailability {
                return "本地模型不可用：\(reason)。可切换到云端模型，或在“设置”中配置。"
            }
        case .cloud:
            if let message = settings.cloudConfig.validationMessage {
                return "云端模型未配置：\(message)。请在“设置”中完善。"
            }
        }
        return nil
    }

    /// 手动生成 / 重新生成分析报告。请求绑定生成开始时的不可变上下文、来源、周期与版本号。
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
        activeGenerationID &+= 1
        let generationID = activeGenerationID
        let requestOrigin = origin
        let requestPeriod = period
        let context = AnalysisReportContextBuilder.build(
            posture: postureStats,
            environment: environmentSummary,
            now: nowProvider(),
            calendar: calendar
        )
        await performGenerate(
            with: provider,
            generationID: generationID,
            context: context,
            origin: requestOrigin,
            period: requestPeriod
        )
    }

    private func performGenerate(
        with provider: AnalysisReportProviding,
        generationID: Int,
        context: AnalysisReportContext,
        origin requestOrigin: RecordOrigin,
        period requestPeriod: AnalysisPeriod
    ) async {
        isGenerating = true
        errorMessage = nil

        do {
            let content = try await provider.generateReport(context: context)
            // 过期请求不得覆盖当前报告、错误提示或生成状态。
            guard generationID == activeGenerationID else { return }
            report = content
            reportProviderName = provider.providerName
            reportOrigin = requestOrigin
            reportPeriod = requestPeriod
            reportGeneratedAt = nowProvider()
            isGenerating = false
        } catch {
            guard generationID == activeGenerationID else { return }
            errorMessage = "生成失败：\(error.localizedDescription)"
            isGenerating = false
        }
    }

    /// 使当前异步生成请求失效并重置生成状态，旧请求完成时将被忽略。
    private func invalidateActiveGeneration() {
        activeGenerationID &+= 1
        isGenerating = false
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
