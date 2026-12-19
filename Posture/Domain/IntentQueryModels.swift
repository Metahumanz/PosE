import Foundation

/// Siri / 快捷指令支持的时间范围：今日、昨日或近七日。
enum PostureStatsQueryPeriod: String, CaseIterable, Identifiable, Sendable {
    case today
    case yesterday
    case last7Days

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "今日"
        case .yesterday: "昨日"
        case .last7Days: "近七日"
        }
    }

    /// 复用 Phase 3 的确定性统计：昨日按“以昨日为基准日、单日窗口”计算，对比前日。
    var analysisPeriod: AnalysisPeriod {
        switch self {
        case .today, .yesterday: .today
        case .last7Days: .last7Days
        }
    }

    var comparisonLabel: String {
        switch self {
        case .today: "较昨日"
        case .yesterday: "较前日"
        case .last7Days: "较前七日"
        }
    }

    func referenceDate(now: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .today, .last7Days:
            return now
        case .yesterday:
            return calendar.date(byAdding: .day, value: -1, to: now) ?? now
        }
    }
}

/// Siri 返回文案的确定性格式化：全部复用现有统计与测量结果，不引入另一套业务状态。
enum SiriSummaryFormatter {
    static func postureOriginPrefix(_ origin: RecordOrigin) -> String {
        switch origin {
        case .real: "真实记录"
        case .simulated: "模拟记录（演示数据，非真实使用情况）"
        }
    }

    static func measurementOriginPrefix(_ origin: RecordOrigin) -> String {
        switch origin {
        case .real: "真实记录（AR 测量）"
        case .simulated: "模拟记录（演示数据，非真实 AR 测量）"
        }
    }

    static func postureStatsDialog(
        stats: PosturePeriodStats,
        periodTitle: String,
        comparisonLabel: String
    ) -> String {
        let prefix = postureOriginPrefix(stats.origin)
        guard stats.hasData else {
            return "\(prefix)：\(periodTitle)暂无监测记录。"
        }
        var text = "\(prefix)\(periodTitle)姿态统计：有效监测 \(InsightsFormatting.duration(stats.effectiveSeconds))，参考姿态占比 \(InsightsFormatting.percent(stats.standardRatio))，异常时长 \(InsightsFormatting.duration(stats.abnormalSeconds))，提醒 \(stats.reminderCount) 次。"
        if stats.hasComparison {
            text += "\(comparisonLabel)参考占比 \(InsightsFormatting.signedPercentPoints(stats.standardRatioDeltaPoints))，异常时长 \(InsightsFormatting.signedDuration(stats.abnormalSecondsDelta))，提醒次数 \(InsightsFormatting.signedCount(stats.reminderCountDelta))。"
        } else {
            text += "上一周期暂无记录，暂无趋势对比。"
        }
        return text
    }

    static func measurementDialog(
        item: MeasureItem,
        origin: RecordOrigin,
        summary: MeasurementItemSummary?,
        calendar: Calendar = .current
    ) -> String {
        let prefix = measurementOriginPrefix(origin)
        guard let summary else {
            return "\(prefix)：暂无\(item.title)的测量记录。"
        }
        let dateText = dateTimeText(summary.latest.createdAt, calendar: calendar)
        if let value = summary.latestValueMeters {
            var text = "\(prefix)：\(item.title)最新为 \(InsightsFormatting.centimeters(value))，记录于 \(dateText)。"
            if let delta = summary.valueDeltaMeters {
                text += "较上次 \(InsightsFormatting.signedCentimeters(delta))。"
            } else {
                text += "暂无更早记录可比较变化。"
            }
            text += "共 \(summary.history.count) 次有效记录。"
            return text
        }
        return "\(prefix)：地面基准点已于 \(dateText) 记录（无数值）。"
    }

    static func measurementBriefLine(_ summary: MeasurementItemSummary) -> String {
        if let value = summary.latestValueMeters {
            var line = "\(summary.item.title) \(InsightsFormatting.centimeters(value))"
            if let delta = summary.valueDeltaMeters {
                line += "（较上次 \(InsightsFormatting.signedCentimeters(delta))）"
            }
            return line
        }
        return "\(summary.item.title)已记录"
    }

    static func combinedSummary(
        stats: PosturePeriodStats,
        periodTitle: String,
        comparisonLabel: String,
        environment: EnvironmentSummary
    ) -> String {
        let prefix = postureOriginPrefix(stats.origin)
        let posturePart: String
        if stats.hasData {
            var line = "有效监测 \(InsightsFormatting.duration(stats.effectiveSeconds))，参考姿态占比 \(InsightsFormatting.percent(stats.standardRatio))，异常时长 \(InsightsFormatting.duration(stats.abnormalSeconds))，提醒 \(stats.reminderCount) 次"
            if stats.hasComparison {
                line += "（\(comparisonLabel)参考占比 \(InsightsFormatting.signedPercentPoints(stats.standardRatioDeltaPoints))）"
            }
            posturePart = line
        } else {
            posturePart = "\(periodTitle)暂无姿态监测记录"
        }
        let environmentPart: String
        if environment.items.isEmpty {
            environmentPart = "暂无环境测量记录"
        } else {
            environmentPart = environment.items.map(measurementBriefLine).joined(separator: "、")
        }
        return "\(prefix)综合摘要（\(periodTitle)）：姿态——\(posturePart)；环境——\(environmentPart)。"
    }

    static func dateTimeText(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        return String(
            format: "%d月%d日 %02d:%02d",
            components.month ?? 0,
            components.day ?? 0,
            components.hour ?? 0,
            components.minute ?? 0
        )
    }
}
