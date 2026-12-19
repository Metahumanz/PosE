import Foundation

/// 记录来源分类：真实使用记录与模拟演示记录分开统计，不混合生成报告。
enum RecordOrigin: String, CaseIterable, Identifiable, Codable, Sendable {
    case real
    case simulated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .real: "真实记录"
        case .simulated: "模拟记录"
        }
    }

    var badgeText: String {
        switch self {
        case .real: "真实使用数据"
        case .simulated: "模拟演示数据 · 非真实使用报告"
        }
    }

    var reportNotice: String {
        switch self {
        case .real: "以下均为真实使用记录（摄像头监测 / AR 测量）。"
        case .simulated: "以下均为模拟演示记录（场景回放视频 / 合成骨架 / 照片模拟空间），不是真实使用数据；请在分析中明确说明这是模拟演示结果。"
        }
    }

    var emptyHint: String {
        switch self {
        case .real:
            "暂无真实记录。真实记录来自摄像头监测与 AR 测量；模拟演示记录不会混入真实使用报告。"
        case .simulated:
            "暂无模拟记录。可在“监测”使用场景回放或合成骨架，或在“测量”的照片模拟空间保存记录。"
        }
    }

    init?(poseSource: PoseSourceKind) {
        switch poseSource {
        case .camera: self = .real
        case .demo, .sceneReplay: self = .simulated
        case .video, .image: return nil
        }
    }

    init?(measureSource: MeasureSourceKind) {
        switch measureSource {
        case .ar: self = .real
        case .simulated: self = .simulated
        }
    }
}

enum AnalysisPeriod: String, CaseIterable, Identifiable, Codable, Sendable {
    case today
    case last7Days

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "今日"
        case .last7Days: "近七日"
        }
    }

    var dayCount: Int {
        switch self {
        case .today: 1
        case .last7Days: 7
        }
    }

    var comparisonLabel: String {
        switch self {
        case .today: "较昨日"
        case .last7Days: "较前七日"
        }
    }
}

/// 监测会话的纯数值输入，供确定性统计计算使用（与 SwiftData 解耦）。
struct SessionStatInput: Equatable, Sendable {
    var startedAt: Date
    var origin: RecordOrigin
    var standardSeconds: TimeInterval
    var suspectSeconds: TimeInterval
    var confirmedSeconds: TimeInterval
    var noPersonSeconds: TimeInterval
    var reminderCount: Int

    /// 有效监测时长：标准 + 疑似 + 确认，不包含无人/检测中时段。
    var effectiveSeconds: TimeInterval { standardSeconds + suspectSeconds + confirmedSeconds }
    /// 异常时长：疑似 + 确认。
    var abnormalSeconds: TimeInterval { suspectSeconds + confirmedSeconds }
}

/// 环境测量记录的纯数值输入。故意不包含世界坐标：趋势只比较数值，不比较不同 AR 会话的坐标系。
struct MeasurementStatInput: Equatable, Sendable {
    var item: MeasureItem
    var valueMeters: Double?
    var createdAt: Date
    var origin: RecordOrigin
}

struct PostureDailyPoint: Equatable, Sendable, Identifiable {
    let day: Date
    let standardSeconds: TimeInterval
    let abnormalSeconds: TimeInterval

    var id: Date { day }
    var standardMinutes: Double { standardSeconds / 60 }
    var abnormalMinutes: Double { abnormalSeconds / 60 }
}

struct PosturePeriodStats: Equatable, Sendable {
    let period: AnalysisPeriod
    let origin: RecordOrigin
    let sessionCount: Int
    let standardSeconds: TimeInterval
    let abnormalSeconds: TimeInterval
    let noPersonSeconds: TimeInterval
    let reminderCount: Int
    let dailyPoints: [PostureDailyPoint]
    let previousSessionCount: Int
    let previousStandardSeconds: TimeInterval
    let previousAbnormalSeconds: TimeInterval
    let previousReminderCount: Int
    let previousEffectiveSeconds: TimeInterval

    /// 有效监测时长（不含无人时段）。
    var effectiveSeconds: TimeInterval { standardSeconds + abnormalSeconds }

    /// 参考姿态占比（标准时长 / 有效监测时长）；无有效时长时为 nil。
    var standardRatio: Double? {
        effectiveSeconds > 0 ? standardSeconds / effectiveSeconds : nil
    }

    var previousStandardRatio: Double? {
        previousEffectiveSeconds > 0 ? previousStandardSeconds / previousEffectiveSeconds : nil
    }

    var hasComparison: Bool { previousSessionCount > 0 }

    /// 参考姿态占比变化（百分点）；上一周期无有效数据时为 nil。
    var standardRatioDeltaPoints: Double? {
        guard let current = standardRatio, let previous = previousStandardRatio else { return nil }
        return (current - previous) * 100
    }

    var abnormalSecondsDelta: TimeInterval? {
        hasComparison ? abnormalSeconds - previousAbnormalSeconds : nil
    }

    var effectiveSecondsDelta: TimeInterval? {
        hasComparison ? effectiveSeconds - previousEffectiveSeconds : nil
    }

    var reminderCountDelta: Int { reminderCount - previousReminderCount }

    var hasData: Bool { sessionCount > 0 }
}

/// 确定性姿态统计：按本地自然日与记录来源筛选，不依赖语言模型。
enum PostureStatistics {
    static func compute(
        inputs: [SessionStatInput],
        origin: RecordOrigin,
        period: AnalysisPeriod,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> PosturePeriodStats {
        let todayStart = calendar.startOfDay(for: now)
        let dayCount = period.dayCount
        let currentStart = calendar.date(byAdding: .day, value: -(dayCount - 1), to: todayStart) ?? todayStart
        let currentEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart.addingTimeInterval(86_400)
        let previousStart = calendar.date(byAdding: .day, value: -dayCount, to: currentStart) ?? currentStart.addingTimeInterval(-Double(dayCount) * 86_400)

        let days: [Date] = (0..<dayCount).map { offset in
            calendar.date(byAdding: .day, value: offset - (dayCount - 1), to: todayStart) ?? todayStart
        }
        var dailyStandard = [TimeInterval](repeating: 0, count: dayCount)
        var dailyAbnormal = [TimeInterval](repeating: 0, count: dayCount)

        var currentSessions: [SessionStatInput] = []
        var previousSessions: [SessionStatInput] = []
        for input in inputs where input.origin == origin {
            if input.startedAt >= currentStart && input.startedAt < currentEnd {
                currentSessions.append(input)
                let dayStart = calendar.startOfDay(for: input.startedAt)
                let offset = calendar.dateComponents([.day], from: currentStart, to: dayStart).day ?? -1
                if offset >= 0 && offset < dayCount {
                    dailyStandard[offset] += input.standardSeconds
                    dailyAbnormal[offset] += input.abnormalSeconds
                }
            } else if input.startedAt >= previousStart && input.startedAt < currentStart {
                previousSessions.append(input)
            }
        }

        let dailyPoints = days.enumerated().map { index, day in
            PostureDailyPoint(
                day: day,
                standardSeconds: dailyStandard[index],
                abnormalSeconds: dailyAbnormal[index]
            )
        }

        return PosturePeriodStats(
            period: period,
            origin: origin,
            sessionCount: currentSessions.count,
            standardSeconds: currentSessions.reduce(0) { $0 + $1.standardSeconds },
            abnormalSeconds: currentSessions.reduce(0) { $0 + $1.abnormalSeconds },
            noPersonSeconds: currentSessions.reduce(0) { $0 + $1.noPersonSeconds },
            reminderCount: currentSessions.reduce(0) { $0 + $1.reminderCount },
            dailyPoints: dailyPoints,
            previousSessionCount: previousSessions.count,
            previousStandardSeconds: previousSessions.reduce(0) { $0 + $1.standardSeconds },
            previousAbnormalSeconds: previousSessions.reduce(0) { $0 + $1.abnormalSeconds },
            previousReminderCount: previousSessions.reduce(0) { $0 + $1.reminderCount },
            previousEffectiveSeconds: previousSessions.reduce(0) { $0 + $1.effectiveSeconds }
        )
    }
}

struct MeasurementTrendPoint: Equatable, Sendable, Identifiable {
    let date: Date
    let valueMeters: Double

    var id: Date { date }
}

struct MeasurementItemSummary: Equatable, Sendable, Identifiable {
    let item: MeasureItem
    /// 该项最新有效记录（地面基准点无数值但记录有效）。
    let latest: MeasurementStatInput
    let previous: MeasurementStatInput?
    /// 按时间升序的历史数值（厘米趋势图用）。
    let history: [MeasurementTrendPoint]

    var id: String { item.rawValue }

    var latestValueMeters: Double? { latest.valueMeters }

    /// 仅比较数值变化，不比较不同 AR 会话的世界坐标。
    var valueDeltaMeters: Double? {
        guard let current = latest.valueMeters, let previousValue = previous?.valueMeters else { return nil }
        return current - previousValue
    }
}

struct EnvironmentSummary: Equatable, Sendable {
    let origin: RecordOrigin
    let items: [MeasurementItemSummary]
    let totalRecordCount: Int

    var isEmpty: Bool { items.isEmpty }
}

/// 环境测量摘要：每个项目的最新有效记录与数值历史变化，按来源分开统计。
enum EnvironmentSummarizer {
    static func summarize(
        inputs: [MeasurementStatInput],
        origin: RecordOrigin,
        historyLimit: Int = 12
    ) -> EnvironmentSummary {
        let filtered = inputs.filter { $0.origin == origin }
        var items: [MeasurementItemSummary] = []

        for item in MeasureItem.allCases {
            let itemRecords = filtered
                .filter { $0.item == item }
                .sorted { $0.createdAt < $1.createdAt }
            // 数值类项目必须有数值才算有效记录；地面基准点有记录即有效。
            let valid = item.axis == .none ? itemRecords : itemRecords.filter { $0.valueMeters != nil }
            guard let latest = valid.last else { continue }
            let previous = valid.dropLast().last
            let numericHistory = item.axis == .none ? [] : valid.compactMap { record -> MeasurementTrendPoint? in
                guard let value = record.valueMeters else { return nil }
                return MeasurementTrendPoint(date: record.createdAt, valueMeters: value)
            }
            let trimmedHistory = numericHistory.count > historyLimit
                ? Array(numericHistory.suffix(historyLimit))
                : numericHistory
            items.append(
                MeasurementItemSummary(
                    item: item,
                    latest: latest,
                    previous: previous,
                    history: trimmedHistory
                )
            )
        }

        return EnvironmentSummary(origin: origin, items: items, totalRecordCount: filtered.count)
    }
}

/// 统计与摘要的展示格式化（确定性，不依赖模型）。
enum InsightsFormatting {
    static func duration(_ seconds: TimeInterval) -> String {
        let value = max(0, seconds)
        if value >= 3600 {
            return String(format: "%.1f 小时", value / 3600)
        }
        if value >= 60 {
            return String(format: "%.1f 分钟", value / 60)
        }
        return String(format: "%.0f 秒", value)
    }

    static func minutes(_ seconds: TimeInterval) -> String {
        String(format: "%.1f 分钟", max(0, seconds) / 60)
    }

    static func percent(_ ratio: Double?) -> String {
        guard let ratio else { return "—" }
        return String(format: "%.1f%%", ratio * 100)
    }

    static func signedPercentPoints(_ delta: Double?) -> String {
        guard let delta else { return "—" }
        return String(format: "%+.1f 个百分点", delta)
    }

    static func signedDuration(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "—" }
        let magnitude = abs(seconds)
        let sign = seconds > 0 ? "+" : (seconds < 0 ? "-" : "")
        if magnitude >= 60 {
            return "\(sign)\(String(format: "%.1f", magnitude / 60)) 分钟"
        }
        return "\(sign)\(String(format: "%.0f", magnitude)) 秒"
    }

    static func signedCount(_ delta: Int) -> String {
        String(format: "%+d 次", delta)
    }

    static func centimeters(_ meters: Double?) -> String {
        MeasurementCalculator.formattedCentimeters(meters)
    }

    static func signedCentimeters(_ deltaMeters: Double?) -> String {
        guard let deltaMeters else { return "—" }
        return String(format: "%+.1f 厘米", deltaMeters * 100)
    }

    static func dayLabel(_ date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "今天" }
        let components = calendar.dateComponents([.month, .day], from: date)
        return "\(components.month ?? 0)/\(components.day ?? 0)"
    }
}
