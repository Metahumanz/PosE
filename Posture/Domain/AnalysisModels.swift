import Foundation

/// 综合分析使用的模型来源。默认本地模型；云端模型需用户显式选择并配置。
enum AnalysisModelSource: String, CaseIterable, Identifiable, Codable, Sendable {
    case local
    case cloud

    var id: String { rawValue }

    var title: String {
        switch self {
        case .local: "本地模型"
        case .cloud: "云端模型"
        }
    }

    var detail: String {
        switch self {
        case .local: "Apple Foundation Models（端侧）"
        case .cloud: "OpenAI 兼容 API（需显式配置，仅发送结构化统计与测量数值）"
        }
    }
}

struct AnalysisReportContent: Codable, Equatable, Sendable {
    var summary: String
    var habitAnalysis: String
    var suggestions: [String]

    /// 清理首尾空白并移除空建议；本地与云端报告共用同一结构校验入口。
    var normalized: AnalysisReportContent {
        AnalysisReportContent(
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            habitAnalysis: habitAnalysis.trimmingCharacters(in: .whitespacesAndNewlines),
            suggestions: suggestions
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }

    var isValid: Bool {
        let cleaned = normalized
        return !cleaned.summary.isEmpty
            && !cleaned.habitAnalysis.isEmpty
            && (3...5).contains(cleaned.suggestions.count)
    }
}

/// OpenAI 兼容云端模型配置；API Key 仅由调用方从钥匙串读取，不写入 UserDefaults。
struct CloudModelConfig: Equatable, Sendable {
    var baseURL: String
    var model: String
    var apiKey: String

    var trimmedBaseURL: String { baseURL.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedModel: String { model.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedAPIKey: String { apiKey.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 拼接 OpenAI 兼容的 /chat/completions 地址；允许用户填写带或不带该后缀的 Base URL。
    var endpointURL: URL? {
        var candidate = trimmedBaseURL
        guard !candidate.isEmpty else { return nil }
        while candidate.hasSuffix("/") {
            candidate.removeLast()
        }
        let path = candidate.hasSuffix("/chat/completions") ? candidate : candidate + "/chat/completions"
        guard let url = URL(string: path),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil else {
            return nil
        }
        return url
    }

    var validationMessage: String? {
        if trimmedBaseURL.isEmpty { return "请填写云端模型 Base URL" }
        if endpointURL == nil { return "Base URL 格式无效，需以 http:// 或 https:// 开头" }
        if trimmedModel.isEmpty { return "请填写云端模型名称" }
        if trimmedAPIKey.isEmpty { return "请填写 API Key（仅保存在本机钥匙串）" }
        return nil
    }

    var isValid: Bool { validationMessage == nil }
}

struct AnalysisContextTrend: Codable, Equatable, Sendable {
    var comparisonPeriod: String
    var hasPreviousData: Bool
    var standardRatioDeltaPoints: Double?
    var abnormalMinutesDelta: Double?
    var effectiveMinutesDelta: Double?
    var reminderCountDelta: Int
}

struct AnalysisContextDaily: Codable, Equatable, Sendable {
    var date: String
    var standardMinutes: Double
    var abnormalMinutes: Double
}

struct AnalysisContextEnvironmentItem: Codable, Equatable, Sendable {
    var item: String
    var latestValueCentimeters: Double?
    var latestMeasuredAt: String
    var previousValueCentimeters: Double?
    var changeCentimeters: Double?
    var historyCentimeters: [Double]
    var recordCount: Int
    var note: String?
}

/// 交给语言模型的结构化上下文：只包含汇总统计与测量数值，不包含摄像头画面或 AR 世界坐标。
struct AnalysisReportContext: Codable, Equatable, Sendable {
    var origin: RecordOrigin
    var originLabel: String
    var dataNotice: String
    var period: AnalysisPeriod
    var periodLabel: String
    var windowDescription: String
    var sessionCount: Int
    var effectiveMinutes: Double
    var standardRatioPercent: Double?
    var abnormalMinutes: Double
    var noPersonMinutes: Double
    var reminderCount: Int
    var trend: AnalysisContextTrend
    var daily: [AnalysisContextDaily]
    var environment: [AnalysisContextEnvironmentItem]
    var environmentRecordCount: Int

    func jsonString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self), let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}

enum AnalysisReportContextBuilder {
    static func build(
        posture: PosturePeriodStats,
        environment: EnvironmentSummary,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> AnalysisReportContext {
        let todayStart = calendar.startOfDay(for: now)
        let firstDay = calendar.date(byAdding: .day, value: -(posture.period.dayCount - 1), to: todayStart) ?? todayStart
        let windowDescription: String
        switch posture.period {
        case .today:
            windowDescription = "今日（\(dayString(todayStart, calendar: calendar))）"
        case .last7Days:
            windowDescription = "近七日（\(dayString(firstDay, calendar: calendar)) 至 \(dayString(todayStart, calendar: calendar))）"
        }

        let environmentItems = environment.items.map { summary in
            AnalysisContextEnvironmentItem(
                item: summary.item.title,
                latestValueCentimeters: summary.latestValueMeters.map { round1($0 * 100) },
                latestMeasuredAt: dayString(summary.latest.createdAt, calendar: calendar),
                previousValueCentimeters: summary.previous?.valueMeters.map { round1($0 * 100) },
                changeCentimeters: summary.valueDeltaMeters.map { round1($0 * 100) },
                historyCentimeters: summary.history.map { round1($0.valueMeters * 100) },
                recordCount: summary.history.count,
                note: summary.item == .groundReference ? "地面基准点无数值" : nil
            )
        }

        return AnalysisReportContext(
            origin: posture.origin,
            originLabel: posture.origin == .real ? "真实记录（摄像头 / AR）" : "模拟演示记录（场景回放 / 合成骨架 / 照片模拟空间）",
            dataNotice: posture.origin.reportNotice,
            period: posture.period,
            periodLabel: posture.period.title,
            windowDescription: windowDescription,
            sessionCount: posture.sessionCount,
            effectiveMinutes: round1(posture.effectiveSeconds / 60),
            standardRatioPercent: posture.standardRatio.map { round1($0 * 100) },
            abnormalMinutes: round1(posture.abnormalSeconds / 60),
            noPersonMinutes: round1(posture.noPersonSeconds / 60),
            reminderCount: posture.reminderCount,
            trend: AnalysisContextTrend(
                comparisonPeriod: posture.period.comparisonLabel,
                hasPreviousData: posture.hasComparison,
                standardRatioDeltaPoints: posture.standardRatioDeltaPoints.map(round1),
                abnormalMinutesDelta: posture.abnormalSecondsDelta.map { round1($0 / 60) },
                effectiveMinutesDelta: posture.effectiveSecondsDelta.map { round1($0 / 60) },
                reminderCountDelta: posture.reminderCountDelta
            ),
            daily: posture.dailyPoints.map { point in
                AnalysisContextDaily(
                    date: dayString(point.day, calendar: calendar),
                    standardMinutes: round1(point.standardMinutes),
                    abnormalMinutes: round1(point.abnormalMinutes)
                )
            },
            environment: environmentItems,
            environmentRecordCount: environment.totalRecordCount
        )
    }

    private static func round1(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private static func dayString(_ date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }
}

/// 发给语言模型的提示词（本地与云端共用，仅结构化文本，不含画面）。
enum AnalysisReportPrompt {
    static let systemInstructions = """
    你是一名坐姿与人体工效学分析助手。请只依据用户提供的结构化统计数据与测量数值进行分析，不要编造未提供的数据，不要做医疗诊断。请用简体中文输出：总体总结、习惯分析、以及 3 到 5 条具体可执行的调整建议。若数据标注为模拟演示记录，必须在总结中明确说明这是模拟演示数据，不代表真实使用情况。
    """

    static func userPrompt(for context: AnalysisReportContext) -> String {
        """
        以下是本机确定性计算得到的坐姿统计与环境测量摘要（JSON）：
        \(context.jsonString())

        请生成综合分析报告：
        1. summary：总体总结（2-3 句，结合有效监测时长、参考姿态占比、异常时长、确认异常次数与趋势）；
        2. habitAnalysis：习惯分析（指出主要问题与变化趋势，并联系环境测量数值）；
        3. suggestions：3-5 条具体、可执行的调整建议（针对坐姿与工作环境测量数值）。
        """
    }

    static func cloudUserPrompt(for context: AnalysisReportContext) -> String {
        userPrompt(for: context) + """

        仅返回一个 JSON 对象，不要包含 Markdown 代码块或额外文字，字段固定为：
        {"summary": "字符串", "habitAnalysis": "字符串", "suggestions": ["字符串", "..."]}
        """
    }
}
