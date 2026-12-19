import AppIntents
import Foundation
import SwiftData

// MARK: - AppEnum 参数类型（复用现有领域枚举）

extension RecordOrigin: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "记录来源" }

    static var caseDisplayRepresentations: [RecordOrigin: DisplayRepresentation] {
        [
            .real: DisplayRepresentation(
                title: "真实记录",
                subtitle: "摄像头监测 / AR 测量",
                image: .init(systemName: "checkmark.seal")
            ),
            .simulated: DisplayRepresentation(
                title: "模拟记录",
                subtitle: "场景回放 / 合成骨架 / 照片模拟空间（非真实数据）",
                image: .init(systemName: "testtube.2")
            )
        ]
    }
}

extension MeasureItem: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "测量项目" }

    static var caseDisplayRepresentations: [MeasureItem: DisplayRepresentation] {
        [
            .groundReference: DisplayRepresentation(title: "地面基准点", subtitle: "单点基准，无数值"),
            .deskHeight: DisplayRepresentation(title: "桌面高度", subtitle: "地面到桌面的竖直高度"),
            .chairHeight: DisplayRepresentation(title: "座椅高度", subtitle: "地面到椅面的竖直高度"),
            .monitorHeightFromDesk: DisplayRepresentation(title: "显示器相对桌面高度", subtitle: "桌面到显示器的竖直高度"),
            .sittingToMonitorDistance: DisplayRepresentation(title: "坐姿位置到显示器水平距离", subtitle: "坐姿观察位置到显示器的水平距离")
        ]
    }
}

extension PostureStatsQueryPeriod: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "统计时间范围" }

    static var caseDisplayRepresentations: [PostureStatsQueryPeriod: DisplayRepresentation] {
        [
            .today: DisplayRepresentation(title: "今日", subtitle: "今天 00:00 至今，对比昨日"),
            .yesterday: DisplayRepresentation(title: "昨日", subtitle: "昨天全天，对比前日"),
            .last7Days: DisplayRepresentation(title: "近七日", subtitle: "含今日在内的最近 7 天，对比前七日")
        ]
    }
}

extension ReminderStyle: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "语音提醒文案风格" }

    static var caseDisplayRepresentations: [ReminderStyle: DisplayRepresentation] {
        [
            .gentle: DisplayRepresentation(title: "温柔", subtitle: "语气柔和、安抚式提醒"),
            .strict: DisplayRepresentation(title: "严厉", subtitle: "直接严肃、强调纠正"),
            .humorous: DisplayRepresentation(title: "幽默", subtitle: "轻松幽默、带点调侃"),
            .concise: DisplayRepresentation(title: "简洁", subtitle: "一句话、最短最直接")
        ]
    }
}

// MARK: - 查询服务（复用 SwiftData 记录与确定性统计）

/// App Intents 的查询服务：只读取共享 SwiftData 存储并用现有领域逻辑计算，不维护独立状态。
@MainActor
enum PostureIntentService {
    static func postureStats(
        period: PostureStatsQueryPeriod,
        origin: RecordOrigin,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> PosturePeriodStats {
        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let inputs = sessions.compactMap(\.statInput)
        let referenceDate = period.referenceDate(now: now, calendar: calendar)
        return PostureStatistics.compute(
            inputs: inputs,
            origin: origin,
            period: period.analysisPeriod,
            now: referenceDate,
            calendar: calendar
        )
    }

    static func environmentSummary(
        origin: RecordOrigin,
        context: ModelContext
    ) throws -> EnvironmentSummary {
        let records = try context.fetch(FetchDescriptor<MeasurementRecord>())
        let inputs = records.compactMap(\.statInput)
        return EnvironmentSummarizer.summarize(inputs: inputs, origin: origin)
    }

    static func latestMeasurement(
        item: MeasureItem,
        origin: RecordOrigin,
        context: ModelContext
    ) throws -> MeasurementItemSummary? {
        let summary = try environmentSummary(origin: origin, context: context)
        return summary.items.first { $0.item == item }
    }

    static func postureStatsDialog(
        period: PostureStatsQueryPeriod,
        origin: RecordOrigin,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> String {
        let stats = try postureStats(period: period, origin: origin, context: context, now: now, calendar: calendar)
        return SiriSummaryFormatter.postureStatsDialog(
            stats: stats,
            periodTitle: period.title,
            comparisonLabel: period.comparisonLabel
        )
    }

    static func measurementDialog(
        item: MeasureItem,
        origin: RecordOrigin,
        context: ModelContext,
        calendar: Calendar = .current
    ) throws -> String {
        let summary = try latestMeasurement(item: item, origin: origin, context: context)
        return SiriSummaryFormatter.measurementDialog(
            item: item,
            origin: origin,
            summary: summary,
            calendar: calendar
        )
    }

    static func combinedSummary(
        period: PostureStatsQueryPeriod,
        origin: RecordOrigin,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> String {
        let stats = try postureStats(period: period, origin: origin, context: context, now: now, calendar: calendar)
        let environment = try environmentSummary(origin: origin, context: context)
        return SiriSummaryFormatter.combinedSummary(
            stats: stats,
            periodTitle: period.title,
            comparisonLabel: period.comparisonLabel,
            environment: environment
        )
    }
}

// MARK: - 设置服务（复用 AppSettings / SharedDefaults）

@MainActor
enum ReminderSettingsService {
    static func setInterval(_ minutes: Int, settings: AppSettings = .shared) -> Int {
        let clamped = min(max(minutes, 1), 120)
        settings.reminderIntervalMinutes = clamped
        return clamped
    }

    static func setStyle(_ style: ReminderStyle, settings: AppSettings = .shared) -> ReminderStyle {
        settings.reminderPhraseStyle = style
        return style
    }

    static func setVoiceEnabled(_ enabled: Bool, settings: AppSettings = .shared) -> Bool {
        settings.voiceReminderEnabled = enabled
        return enabled
    }

    static func currentSummary(settings: AppSettings = .shared) -> String {
        let voiceText = settings.voiceReminderEnabled ? "已开启" : "已关闭"
        return "当前提醒设置：间隔 \(settings.reminderIntervalMinutes) 分钟，语音提醒\(voiceText)，文案风格\(settings.reminderPhraseStyle.title)。"
    }
}
