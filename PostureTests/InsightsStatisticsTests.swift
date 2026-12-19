import Foundation
import Testing
@testable import Posture

@Suite("InsightsStatistics")
struct InsightsStatisticsTests {
    @Test("今日统计按来源分离，无人时段不计入有效时长，并计算与昨日的趋势")
    func todayStatsSeparatesOriginsAndExcludesNoPerson() {
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19)
        let inputs: [SessionStatInput] = [
            Self.session(
                at: Self.utcDate(2026, 12, 19, 9),
                origin: .real,
                standard: 100,
                suspect: 20,
                confirmed: 30,
                noPerson: 50,
                reminders: 2
            ),
            Self.session(
                at: Self.utcDate(2026, 12, 19, 10),
                origin: .simulated,
                standard: 200
            ),
            Self.session(
                at: Self.utcDate(2026, 12, 18, 15),
                origin: .real,
                standard: 60,
                confirmed: 20,
                noPerson: 10,
                reminders: 1
            )
        ]

        let real = PostureStatistics.compute(inputs: inputs, origin: .real, period: .today, now: now, calendar: calendar)
        #expect(real.sessionCount == 1)
        #expect(real.standardSeconds == 100)
        #expect(real.abnormalSeconds == 50)
        #expect(real.effectiveSeconds == 150)
        #expect(real.noPersonSeconds == 50)
        #expect(abs((real.standardRatio ?? -1) - 100.0 / 150.0) < 0.0001)
        #expect(real.reminderCount == 2)
        #expect(real.dailyPoints.count == 1)
        #expect(real.dailyPoints[0].standardSeconds == 100)
        #expect(real.dailyPoints[0].abnormalSeconds == 50)
        #expect(real.hasComparison)
        #expect(abs((real.standardRatioDeltaPoints ?? 0) - ((100.0 / 150.0 - 60.0 / 80.0) * 100)) < 0.0001)
        #expect(real.abnormalSecondsDelta == 30)
        #expect(real.effectiveSecondsDelta == 70)
        #expect(real.reminderCountDelta == 1)

        let simulated = PostureStatistics.compute(inputs: inputs, origin: .simulated, period: .today, now: now, calendar: calendar)
        #expect(simulated.sessionCount == 1)
        #expect(simulated.standardSeconds == 200)
        #expect(simulated.standardRatio == 1)
        #expect(simulated.reminderCount == 0)
        #expect(!simulated.hasComparison)
        #expect(simulated.standardRatioDeltaPoints == nil)
        #expect(simulated.abnormalSecondsDelta == nil)
        #expect(simulated.effectiveSecondsDelta == nil)
    }

    @Test("近七日统计覆盖七日分桶与前七日对比")
    func lastSevenDaysBucketsAndPreviousWindow() {
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19)
        let inputs: [SessionStatInput] = [
            Self.session(at: Self.utcDate(2026, 12, 19, 9), origin: .real, standard: 60, confirmed: 60, reminders: 1),
            Self.session(at: Self.utcDate(2026, 12, 13, 9), origin: .real, standard: 120),
            Self.session(at: Self.utcDate(2026, 12, 12, 9), origin: .real, standard: 90, confirmed: 30, reminders: 2),
            Self.session(at: Self.utcDate(2026, 12, 5, 9), origin: .real, standard: 999, reminders: 5)
        ]

        let stats = PostureStatistics.compute(inputs: inputs, origin: .real, period: .last7Days, now: now, calendar: calendar)
        #expect(stats.sessionCount == 2)
        #expect(stats.standardSeconds == 180)
        #expect(stats.abnormalSeconds == 60)
        #expect(stats.effectiveSeconds == 240)
        #expect(stats.reminderCount == 1)
        #expect(stats.dailyPoints.count == 7)
        #expect(calendar.isDate(stats.dailyPoints.first?.day ?? now, inSameDayAs: Self.utcDate(2026, 12, 13)))
        #expect(calendar.isDate(stats.dailyPoints.last?.day ?? now, inSameDayAs: Self.utcDate(2026, 12, 19)))
        #expect(stats.dailyPoints.first?.standardSeconds == 120)
        #expect(stats.dailyPoints.last?.standardSeconds == 60)
        #expect(stats.dailyPoints.last?.abnormalSeconds == 60)
        #expect(stats.previousSessionCount == 1)
        #expect(stats.previousEffectiveSeconds == 120)
        #expect(stats.abnormalSecondsDelta == 30)
        #expect(stats.reminderCountDelta == -1)
    }

    @Test("无记录时返回空统计与占位分桶")
    func emptyStats() {
        let stats = PostureStatistics.compute(
            inputs: [],
            origin: .real,
            period: .last7Days,
            now: Self.utcDate(2026, 12, 19),
            calendar: Self.makeCalendar()
        )
        #expect(!stats.hasData)
        #expect(stats.sessionCount == 0)
        #expect(stats.standardRatio == nil)
        #expect(stats.standardRatioDeltaPoints == nil)
        #expect(stats.dailyPoints.count == 7)
        #expect(stats.dailyPoints.allSatisfy { $0.standardSeconds == 0 && $0.abnormalSeconds == 0 })
    }

    @Test("环境摘要按来源分离，只比较数值变化，不包含世界坐标")
    func environmentSummarySeparatesOriginsAndComparesValues() throws {
        let inputs: [MeasurementStatInput] = [
            .init(item: .deskHeight, valueMeters: 0.74, createdAt: Self.utcDate(2026, 12, 15), origin: .real),
            .init(item: .deskHeight, valueMeters: 0.76, createdAt: Self.utcDate(2026, 12, 17), origin: .real),
            .init(item: .deskHeight, valueMeters: 0.50, createdAt: Self.utcDate(2026, 12, 18), origin: .simulated),
            .init(item: .monitorHeightFromDesk, valueMeters: 0.31, createdAt: Self.utcDate(2026, 12, 16), origin: .real),
            .init(item: .groundReference, valueMeters: nil, createdAt: Self.utcDate(2026, 12, 14), origin: .real),
            .init(item: .groundReference, valueMeters: nil, createdAt: Self.utcDate(2026, 12, 18), origin: .real)
        ]

        let real = EnvironmentSummarizer.summarize(inputs: inputs, origin: .real)
        #expect(real.totalRecordCount == 5)
        #expect(real.items.map(\.item) == [.groundReference, .deskHeight, .monitorHeightFromDesk])

        let ground = try #require(real.items.first { $0.item == .groundReference })
        #expect(ground.latestValueMeters == nil)
        #expect(ground.valueDeltaMeters == nil)
        #expect(ground.history.isEmpty)
        #expect(ground.latest.createdAt == Self.utcDate(2026, 12, 18))

        let desk = try #require(real.items.first { $0.item == .deskHeight })
        #expect(desk.latestValueMeters == 0.76)
        #expect(abs((desk.valueDeltaMeters ?? 0) - 0.02) < 0.0001)
        #expect(desk.history.map(\.valueMeters) == [0.74, 0.76])

        let monitor = try #require(real.items.first { $0.item == .monitorHeightFromDesk })
        #expect(monitor.latestValueMeters == 0.31)
        #expect(monitor.valueDeltaMeters == nil)
        #expect(monitor.history.count == 1)

        let simulated = EnvironmentSummarizer.summarize(inputs: inputs, origin: .simulated)
        #expect(simulated.totalRecordCount == 1)
        #expect(simulated.items.map(\.item) == [.deskHeight])
        #expect(simulated.items.first?.latestValueMeters == 0.50)
        #expect(simulated.items.first?.history.count == 1)
        #expect(simulated.items.first?.valueDeltaMeters == nil)
    }

    @Test("分析上下文包含结构化统计与模拟标识，且不含世界坐标或画面字段")
    func contextBuilder() throws {
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19)
        let inputs: [SessionStatInput] = [
            Self.session(at: Self.utcDate(2026, 12, 19, 9), origin: .simulated, standard: 120, reminders: 1)
        ]
        let stats = PostureStatistics.compute(inputs: inputs, origin: .simulated, period: .last7Days, now: now, calendar: calendar)
        let environment = EnvironmentSummarizer.summarize(
            inputs: [
                .init(item: .sittingToMonitorDistance, valueMeters: 0.75, createdAt: Self.utcDate(2026, 12, 18), origin: .simulated),
                .init(item: .sittingToMonitorDistance, valueMeters: 0.80, createdAt: now, origin: .simulated)
            ],
            origin: .simulated
        )
        let context = AnalysisReportContextBuilder.build(posture: stats, environment: environment, now: now, calendar: calendar)

        #expect(context.origin == .simulated)
        #expect(context.originLabel.contains("模拟"))
        #expect(context.dataNotice.contains("模拟演示记录"))
        #expect(context.period == .last7Days)
        #expect(context.windowDescription.contains("2026-12-13"))
        #expect(context.windowDescription.contains("2026-12-19"))
        #expect(context.effectiveMinutes == 2.0)
        #expect(context.standardRatioPercent == 100.0)
        #expect(context.trend.reminderCountDelta == 1)

        let environmentItem = try #require(context.environment.first)
        #expect(environmentItem.changeCentimeters == 5.0)
        #expect(environmentItem.historyCentimeters == [75.0, 80.0])
        #expect(environmentItem.latestValueCentimeters == 80.0)

        let json = context.jsonString()
        #expect(json.contains("\"effectiveMinutes\""))
        #expect(!json.contains("startX"))
        #expect(!json.contains("endX"))
        #expect(!json.contains("startPoint"))
        let decoded = try JSONDecoder().decode(AnalysisReportContext.self, from: Data(json.utf8))
        #expect(decoded == context)

        let prompt = AnalysisReportPrompt.userPrompt(for: context)
        #expect(prompt.contains("模拟演示记录"))
        #expect(prompt.contains("habitAnalysis"))
        #expect(prompt.contains("suggestions"))

        let realStats = PostureStatistics.compute(inputs: [], origin: .real, period: .today, now: now, calendar: calendar)
        let realContext = AnalysisReportContextBuilder.build(
            posture: realStats,
            environment: EnvironmentSummarizer.summarize(inputs: [], origin: .real),
            now: now,
            calendar: calendar
        )
        #expect(realContext.originLabel.contains("真实"))
        #expect(realContext.dataNotice.contains("真实使用记录"))
        #expect(realContext.environment.isEmpty)
    }

    @Test("格式化与四种提醒文案风格")
    func formattingAndReminderStyles() {
        #expect(InsightsFormatting.duration(150) == "2.5 分钟")
        #expect(InsightsFormatting.duration(45) == "45 秒")
        #expect(InsightsFormatting.duration(5400) == "1.5 小时")
        #expect(InsightsFormatting.percent(0.6667) == "66.7%")
        #expect(InsightsFormatting.percent(nil) == "—")
        #expect(InsightsFormatting.signedPercentPoints(5) == "+5.0 个百分点")
        #expect(InsightsFormatting.signedDuration(90) == "+1.5 分钟")
        #expect(InsightsFormatting.signedDuration(-30) == "-30 秒")
        #expect(InsightsFormatting.signedDuration(nil) == "—")
        #expect(InsightsFormatting.signedCount(-2) == "-2 次")
        #expect(InsightsFormatting.signedCentimeters(0.02) == "+2.0 厘米")
        #expect(InsightsFormatting.signedCentimeters(nil) == "—")

        for postureClass in [PostureClass.forwardHead, .trunkLean] {
            let texts = ReminderStyle.allCases.map { PosturePhrases.reminder(for: postureClass, style: $0) }
            #expect(texts.allSatisfy { !$0.isEmpty })
            #expect(Set(texts).count == ReminderStyle.allCases.count)
        }
        let recoveries = ReminderStyle.allCases.map { PosturePhrases.recovery(for: .forwardHead, style: $0) }
        #expect(Set(recoveries).count == ReminderStyle.allCases.count)
        #expect(ReminderStyle.allCases.map(\.title) == ["温柔", "严厉", "幽默", "简洁"])
    }

    // MARK: - Helpers

    private static func makeCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        return calendar
    }

    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        makeCalendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static func session(
        at date: Date,
        origin: RecordOrigin,
        standard: TimeInterval = 0,
        suspect: TimeInterval = 0,
        confirmed: TimeInterval = 0,
        noPerson: TimeInterval = 0,
        reminders: Int = 0
    ) -> SessionStatInput {
        SessionStatInput(
            startedAt: date,
            origin: origin,
            standardSeconds: standard,
            suspectSeconds: suspect,
            confirmedSeconds: confirmed,
            noPersonSeconds: noPerson,
            reminderCount: reminders
        )
    }
}
