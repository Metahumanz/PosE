import AppIntents
import Foundation
import SwiftData
import Testing
import simd
@testable import Posture

@Suite("SiriIntentServices")
@MainActor
struct SiriIntentServicesTests {
    @Test("姿态统计查询：今日/昨日/近七日、真实与模拟隔离、无记录说明")
    func postureStatsQueries() throws {
        let context = ModelContext(try makeContainer())
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19, 12, calendar: calendar)

        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 19, 9, calendar: calendar),
            source: .camera,
            standard: 120,
            suspect: 20,
            confirmed: 40,
            noPerson: 30,
            reminders: 1
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 18, 9, calendar: calendar),
            source: .camera,
            standard: 60,
            confirmed: 60,
            reminders: 2
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 15, 9, calendar: calendar),
            source: .camera,
            standard: 300
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 10, 9, calendar: calendar),
            source: .camera,
            standard: 120
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 19, 10, calendar: calendar),
            source: .demo,
            standard: 999,
            reminders: 3
        )
        // 视频/图片来源不参与真实或模拟统计
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 19, 11, calendar: calendar),
            source: .video,
            standard: 500
        )

        // 今日真实记录：有效 3.0 分钟，占比 66.7%，异常 1.0 分钟，提醒 1 次，较昨日 +16.7 个百分点
        let today = try PostureIntentService.postureStats(
            period: .today,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(today.sessionCount == 1)
        #expect(today.standardSeconds == 120)
        #expect(today.effectiveSeconds == 180)
        #expect(today.abnormalSeconds == 60)
        #expect(today.reminderCount == 1)
        let todayDialog = try PostureIntentService.postureStatsDialog(
            period: .today,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(todayDialog.contains("真实记录今日姿态统计"))
        #expect(todayDialog.contains("3.0 分钟"))
        #expect(todayDialog.contains("66.7%"))
        #expect(todayDialog.contains("1.0 分钟"))
        #expect(todayDialog.contains("确认异常 1 次"))
        #expect(todayDialog.contains("较昨日"))
        #expect(todayDialog.contains("+16.7 个百分点"))
        #expect(todayDialog.contains("-1 次"))
        #expect(!todayDialog.contains("模拟"))

        // 昨日真实记录：昨天全天，对比前日（无记录）
        let yesterday = try PostureIntentService.postureStats(
            period: .yesterday,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(yesterday.sessionCount == 1)
        #expect(yesterday.standardSeconds == 60)
        #expect(yesterday.effectiveSeconds == 120)
        let yesterdayDialog = try PostureIntentService.postureStatsDialog(
            period: .yesterday,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(yesterdayDialog.contains("真实记录昨日姿态统计"))
        #expect(yesterdayDialog.contains("2.0 分钟"))
        #expect(yesterdayDialog.contains("50.0%"))
        #expect(yesterdayDialog.contains("上一周期暂无记录"))

        // 近七日：含今日、昨日、12/15；对比前七日（12/10 标准 120 秒）
        let week = try PostureIntentService.postureStats(
            period: .last7Days,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(week.sessionCount == 3)
        #expect(week.standardSeconds == 480)
        #expect(week.effectiveSeconds == 600)
        #expect(week.reminderCount == 3)
        #expect(abs((week.standardRatio ?? -1) - 0.8) < 0.0001)
        #expect(abs((week.standardRatioDeltaPoints ?? 0) - (-20.0)) < 0.0001)
        let weekDialog = try PostureIntentService.postureStatsDialog(
            period: .last7Days,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(weekDialog.contains("真实记录近七日姿态统计"))
        #expect(weekDialog.contains("10.0 分钟"))
        #expect(weekDialog.contains("80.0%"))
        #expect(weekDialog.contains("较前七日"))
        #expect(weekDialog.contains("-20.0 个百分点"))

        // 模拟记录单独统计，明确标注，不混入真实记录
        let simulated = try PostureIntentService.postureStats(
            period: .today,
            origin: .simulated,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(simulated.sessionCount == 1)
        #expect(simulated.standardSeconds == 999)
        #expect(simulated.reminderCount == 3)
        let simulatedDialog = try PostureIntentService.postureStatsDialog(
            period: .today,
            origin: .simulated,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(simulatedDialog.contains("模拟记录（演示数据，非真实使用情况）今日姿态统计"))
        #expect(simulatedDialog.contains("100.0%"))

        // 模拟记录无昨日数据时如实说明
        let simulatedYesterday = try PostureIntentService.postureStatsDialog(
            period: .yesterday,
            origin: .simulated,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(simulatedYesterday.contains("模拟记录（演示数据，非真实使用情况）：昨日暂无监测记录。"))
    }

    @Test("环境测量查询：按项目与来源隔离，返回最新值与数值变化")
    func measurementQueries() throws {
        let context = ModelContext(try makeContainer())
        let calendar = Self.makeCalendar()
        let start = SIMD3<Float>(0.70, 0, 0)
        let desk = SIMD3<Float>(0.75, 0.74, 0)
        let chair = SIMD3<Float>(0.15, 0.45, 0)

        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.74,
            start: start,
            end: desk,
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 15, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.76,
            start: start,
            end: desk,
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 17, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.50,
            start: start,
            end: desk,
            source: .simulated,
            createdAt: Self.utcDate(2026, 12, 18, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .groundReference,
            valueMeters: nil,
            start: start,
            end: nil,
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 16, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .chairHeight,
            valueMeters: 0.45,
            start: start,
            end: chair,
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 16, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .monitorHeightFromDesk,
            valueMeters: 0.31,
            start: desk,
            end: SIMD3<Float>(0.85, 1.05, 0),
            source: .simulated,
            createdAt: Self.utcDate(2026, 12, 18, 12, calendar: calendar)
        )

        let deskRealSummary = try #require(
            try PostureIntentService.latestMeasurement(item: .deskHeight, origin: .real, context: context)
        )
        #expect(deskRealSummary.latestValueMeters == 0.76)
        #expect(abs((deskRealSummary.valueDeltaMeters ?? 0) - 0.02) < 0.0001)
        #expect(deskRealSummary.history.count == 2)

        let deskRealDialog = try PostureIntentService.measurementDialog(
            item: .deskHeight,
            origin: .real,
            context: context,
            calendar: calendar
        )
        #expect(deskRealDialog.contains("真实记录（AR 测量）"))
        #expect(deskRealDialog.contains("桌面高度最新为 76.0 厘米"))
        #expect(deskRealDialog.contains("记录于 12月17日 12:00"))
        #expect(deskRealDialog.contains("较上次 +2.0 厘米"))
        #expect(deskRealDialog.contains("共 2 次有效记录"))
        #expect(!deskRealDialog.contains("50.0"))

        let deskSimulatedDialog = try PostureIntentService.measurementDialog(
            item: .deskHeight,
            origin: .simulated,
            context: context,
            calendar: calendar
        )
        #expect(deskSimulatedDialog.contains("模拟记录（演示数据，非真实 AR 测量）"))
        #expect(deskSimulatedDialog.contains("50.0 厘米"))
        #expect(deskSimulatedDialog.contains("暂无更早记录可比较变化"))
        #expect(deskSimulatedDialog.contains("共 1 次有效记录"))
        #expect(!deskSimulatedDialog.contains("76.0"))

        let groundDialog = try PostureIntentService.measurementDialog(
            item: .groundReference,
            origin: .real,
            context: context,
            calendar: calendar
        )
        #expect(groundDialog.contains("地面基准点"))
        #expect(groundDialog.contains("无数值"))

        let chairSimulated = try PostureIntentService.measurementDialog(
            item: .chairHeight,
            origin: .simulated,
            context: context,
            calendar: calendar
        )
        #expect(chairSimulated.contains("暂无座椅高度的测量记录"))

        let monitorReal = try PostureIntentService.measurementDialog(
            item: .monitorHeightFromDesk,
            origin: .real,
            context: context,
            calendar: calendar
        )
        #expect(monitorReal.contains("暂无显示器相对桌面高度的测量记录"))

        let monitorSimulated = try PostureIntentService.measurementDialog(
            item: .monitorHeightFromDesk,
            origin: .simulated,
            context: context,
            calendar: calendar
        )
        #expect(monitorSimulated.contains("31.0 厘米"))

        let sittingReal = try PostureIntentService.measurementDialog(
            item: .sittingToMonitorDistance,
            origin: .real,
            context: context,
            calendar: calendar
        )
        #expect(sittingReal.contains("暂无坐姿位置到显示器水平距离的测量记录"))
    }

    @Test("综合摘要组合姿态与环境数据，并严格区分真实与模拟")
    func combinedSummary() throws {
        let context = ModelContext(try makeContainer())
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19, 12, calendar: calendar)
        let start = SIMD3<Float>(0.70, 0, 0)

        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 19, 9, calendar: calendar),
            source: .camera,
            standard: 120,
            suspect: 20,
            confirmed: 40,
            noPerson: 30,
            reminders: 1
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 18, 9, calendar: calendar),
            source: .camera,
            standard: 60,
            confirmed: 60,
            reminders: 2
        )
        insertSession(
            into: context,
            startedAt: Self.utcDate(2026, 12, 19, 10, calendar: calendar),
            source: .demo,
            standard: 999
        )
        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.74,
            start: start,
            end: SIMD3<Float>(0.75, 0.74, 0),
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 15, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.76,
            start: start,
            end: SIMD3<Float>(0.75, 0.74, 0),
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 17, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .deskHeight,
            valueMeters: 0.50,
            start: start,
            end: SIMD3<Float>(0.75, 0.74, 0),
            source: .simulated,
            createdAt: Self.utcDate(2026, 12, 18, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .chairHeight,
            valueMeters: 0.45,
            start: start,
            end: SIMD3<Float>(0.15, 0.45, 0),
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 16, 12, calendar: calendar)
        )
        insertMeasurement(
            into: context,
            item: .groundReference,
            valueMeters: nil,
            start: start,
            end: nil,
            source: .ar,
            createdAt: Self.utcDate(2026, 12, 16, 12, calendar: calendar)
        )

        let realSummary = try PostureIntentService.combinedSummary(
            period: .today,
            origin: .real,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(realSummary.contains("真实记录综合摘要（今日）"))
        #expect(realSummary.contains("姿态——有效监测 3.0 分钟"))
        #expect(realSummary.contains("参考姿态占比 66.7%"))
        #expect(realSummary.contains("确认异常 1 次"))
        #expect(realSummary.contains("（较昨日参考占比 +16.7 个百分点）"))
        #expect(realSummary.contains("环境——地面基准点已记录"))
        #expect(realSummary.contains("桌面高度 76.0 厘米（较上次 +2.0 厘米）"))
        #expect(realSummary.contains("座椅高度 45.0 厘米"))
        #expect(!realSummary.contains("50.0 厘米"))
        #expect(!realSummary.contains("模拟"))

        let simulatedSummary = try PostureIntentService.combinedSummary(
            period: .today,
            origin: .simulated,
            context: context,
            now: now,
            calendar: calendar
        )
        #expect(simulatedSummary.contains("模拟记录（演示数据，非真实使用情况）综合摘要（今日）"))
        #expect(simulatedSummary.contains("桌面高度 50.0 厘米"))
        #expect(!simulatedSummary.contains("76.0"))
        #expect(!simulatedSummary.contains("45.0"))

        // 空数据
        let emptyContext = ModelContext(try makeContainer())
        let emptySummary = try PostureIntentService.combinedSummary(
            period: .last7Days,
            origin: .real,
            context: emptyContext,
            now: now,
            calendar: calendar
        )
        #expect(emptySummary.contains("真实记录综合摘要（近七日）"))
        #expect(emptySummary.contains("近七日暂无姿态监测记录"))
        #expect(emptySummary.contains("暂无环境测量记录"))
    }

    @Test("时间范围参数映射到统计窗口与对比标签")
    func queryPeriodMapping() throws {
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19, 12, calendar: calendar)

        #expect(PostureStatsQueryPeriod.today.title == "今日")
        #expect(PostureStatsQueryPeriod.today.analysisPeriod == .today)
        #expect(PostureStatsQueryPeriod.today.comparisonLabel == "较昨日")
        #expect(PostureStatsQueryPeriod.today.referenceDate(now: now, calendar: calendar) == now)

        #expect(PostureStatsQueryPeriod.yesterday.title == "昨日")
        #expect(PostureStatsQueryPeriod.yesterday.analysisPeriod == .today)
        #expect(PostureStatsQueryPeriod.yesterday.comparisonLabel == "较前日")
        let yesterdayRef = PostureStatsQueryPeriod.yesterday.referenceDate(now: now, calendar: calendar)
        #expect(calendar.isDate(yesterdayRef, inSameDayAs: Self.utcDate(2026, 12, 18, 12, calendar: calendar)))
        #expect(yesterdayRef == Self.utcDate(2026, 12, 18, 12, calendar: calendar))

        #expect(PostureStatsQueryPeriod.last7Days.title == "近七日")
        #expect(PostureStatsQueryPeriod.last7Days.analysisPeriod == .last7Days)
        #expect(PostureStatsQueryPeriod.last7Days.comparisonLabel == "较前七日")
        #expect(PostureStatsQueryPeriod.last7Days.referenceDate(now: now, calendar: calendar) == now)
    }

    @Test("提醒设置修改：间隔边界、文案风格与语音开关持久化到 AppSettings/SharedDefaults")
    func reminderSettings() {
        let settings = AppSettings.shared
        let oldInterval = settings.reminderIntervalMinutes
        let oldStyle = settings.reminderPhraseStyle
        let oldVoice = settings.voiceReminderEnabled
        defer {
            settings.reminderIntervalMinutes = oldInterval
            settings.reminderPhraseStyle = oldStyle
            settings.voiceReminderEnabled = oldVoice
        }

        #expect(ReminderSettingsService.setInterval(45) == 45)
        #expect(settings.reminderIntervalMinutes == 45)
        #expect(SharedDefaults.reminderIntervalMinutes == 45)

        #expect(ReminderSettingsService.setInterval(0) == 1)
        #expect(settings.reminderIntervalMinutes == 1)
        #expect(ReminderSettingsService.setInterval(999) == 120)
        #expect(settings.reminderIntervalMinutes == 120)
        #expect(ReminderSettingsService.setInterval(-5) == 1)
        #expect(settings.reminderIntervalMinutes == 1)

        #expect(ReminderSettingsService.setStyle(.humorous) == .humorous)
        #expect(settings.reminderPhraseStyle == .humorous)
        #expect(SharedDefaults.reminderPhraseStyle == .humorous)

        #expect(ReminderSettingsService.setVoiceEnabled(false) == false)
        #expect(settings.voiceReminderEnabled == false)
        #expect(SharedDefaults.voiceReminderEnabled == false)

        #expect(ReminderSettingsService.setVoiceEnabled(true) == true)
        #expect(settings.voiceReminderEnabled == true)

        let summary = ReminderSettingsService.currentSummary()
        #expect(summary.contains("间隔 1 分钟"))
        #expect(summary.contains("语音提醒已开启"))
        #expect(summary.contains("幽默"))
    }

    @Test("路由指令：开始/结束监测与打开环境测量的页面衔接")
    func routerCommands() throws {
        let router = AppRouter.shared
        let oldTab = router.selectedTab
        defer {
            if let command = router.monitorCommand {
                router.consumeMonitorCommand(command.id)
            }
            router.selectedTab = oldTab
        }

        router.openMonitoringAndStart()
        #expect(router.selectedTab == .monitor)
        let startCommand = try #require(router.monitorCommand)
        #expect(startCommand.action == .start)

        // 错误 id 不会清除指令
        router.consumeMonitorCommand(UUID())
        #expect(router.monitorCommand == startCommand)
        router.consumeMonitorCommand(startCommand.id)
        #expect(router.monitorCommand == nil)

        router.openEnvironmentMeasure()
        #expect(router.selectedTab == .measure)

        router.openMonitoringAndStop()
        #expect(router.selectedTab == .monitor)
        let stopCommand = try #require(router.monitorCommand)
        #expect(stopCommand.action == .stop)
        router.consumeMonitorCommand(stopCommand.id)
        #expect(router.monitorCommand == nil)
    }

    @Test("最近姿态与测距快照附带来源标记，旧快照来源未知不推定为真实")
    func latestStatusDialogMarksSources() {
        let calendar = Self.makeCalendar()
        let date = Self.utcDate(2026, 12, 19, 9, calendar: calendar)

        let simulatedSnapshot = PostureSnapshot(
            date: date,
            state: .partialNormal(.headOnly),
            jointCount: 5,
            trunkAngleDegrees: nil,
            headForwardRatio: 0.08,
            source: .sceneReplay
        )
        let simulatedDialog = SiriSummaryFormatter.latestStatusDialog(
            snapshot: simulatedSnapshot,
            measurementMeters: 0.5,
            measurementSource: .simulated,
            intervalMinutes: 30,
            calendar: calendar
        )
        #expect(simulatedDialog.contains("模拟记录（场景回放（演示视频）"))
        #expect(simulatedDialog.contains("模拟记录（照片模拟空间"))
        #expect(!simulatedDialog.contains("真实记录"))

        let realSnapshot = PostureSnapshot(
            date: date,
            state: .normal,
            jointCount: 12,
            trunkAngleDegrees: 2,
            headForwardRatio: 0.06,
            source: .camera
        )
        let realDialog = SiriSummaryFormatter.latestStatusDialog(
            snapshot: realSnapshot,
            measurementMeters: 0.74,
            measurementSource: .ar,
            intervalMinutes: 30,
            calendar: calendar
        )
        #expect(realDialog.contains("真实记录（摄像头监测）"))
        #expect(realDialog.contains("真实记录（AR 测量）"))

        // 旧快照缺少来源字段：解码为 nil，并如实标注来源未知，不默认推定为真实。
        let baseSnapshot = PostureSnapshot(
            date: date,
            state: .normal,
            jointCount: 10,
            trunkAngleDegrees: 3,
            headForwardRatio: 0.05,
            source: .camera
        )
        let encodedData = try? JSONEncoder().encode(baseSnapshot)
        if let encodedData,
           let object = try? JSONSerialization.jsonObject(with: encodedData) as? [String: Any] {
            var legacyObject = object
            legacyObject.removeValue(forKey: "sourceRawValue")
            let legacyData = try? JSONSerialization.data(withJSONObject: legacyObject)
            let legacy = legacyData.flatMap { try? JSONDecoder().decode(PostureSnapshot.self, from: $0) }
            #expect(legacy?.source == nil)
            let legacyDialog = SiriSummaryFormatter.latestStatusDialog(
                snapshot: legacy,
                measurementMeters: 0.7,
                measurementSource: nil,
                intervalMinutes: 30,
                calendar: calendar
            )
            #expect(legacyDialog.contains("来源未知（旧记录未标记来源，不推定真实）"))
            #expect(!legacyDialog.contains("真实记录"))
        } else {
            Issue.record("旧快照 JSON 应可兼容解码")
        }
        #expect(SiriSummaryFormatter.measurementSnapshotSourceDescription(nil).contains("来源未知"))
    }

    @Test("Intent 默认参数符合默认真实记录与今日/近七日约定")
    func intentDefaults() {
        let statsIntent = QueryPostureStatsIntent()
        #expect(statsIntent.period == .today)
        #expect(statsIntent.origin == .real)

        let measurementIntent = QueryLatestMeasurementIntent()
        #expect(measurementIntent.item == .deskHeight)
        #expect(measurementIntent.origin == .real)

        let summarizeIntent = SummarizeWorkplaceIntent()
        #expect(summarizeIntent.period == .last7Days)
        #expect(summarizeIntent.origin == .real)

        let intervalIntent = SetReminderIntervalIntent()
        #expect(intervalIntent.minutes == 30)

        let styleIntent = SetReminderStyleIntent()
        #expect(styleIntent.style == .gentle)

        let voiceIntent = SetVoiceReminderIntent()
        #expect(voiceIntent.enabled == true)

        // App Shortcuts 注册数量（保留原有入口并扩展新动作）
        #expect(PostureShortcuts.appShortcuts.count >= 9)
    }

    @Test("核心查询与设置 Intent 在 iOS 27.3 暴露为 Siri AI Tool")
    func toolIntentConformance() {
        if #available(iOS 27.3, *) {
            let tools: [any ToolIntent] = [
                QueryPostureStatsIntent(),
                QueryPostureStatusIntent(),
                QueryLatestMeasurementIntent(),
                SummarizeWorkplaceIntent(),
                SetReminderIntervalIntent(),
                SetReminderStyleIntent(),
                SetVoiceReminderIntent()
            ]
            #expect(tools.count == 7)
        }
        // 模拟器运行时为 iOS 27.0 时不会执行上面的 27.3 分支；
        // 测试目标仍会随 App 以 iOS 27.3 SDK 编译，从而验证 ToolIntent 一致性声明可编译。
    }

    // MARK: - Helpers

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: MonitoringSessionRecord.self,
            PostureEpisodeRecord.self,
            MeasurementRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func insertSession(
        into context: ModelContext,
        startedAt: Date,
        source: PoseSourceKind,
        standard: Double,
        suspect: Double = 0,
        confirmed: Double = 0,
        noPerson: Double = 0,
        reminders: Int = 0
    ) {
        let session = MonitoringSessionRecord(startedAt: startedAt, source: source)
        session.standardSeconds = standard
        session.suspectSeconds = suspect
        session.confirmedSeconds = confirmed
        session.noPersonSeconds = noPerson
        session.confirmedEpisodeCount = reminders
        session.endedAt = startedAt.addingTimeInterval(standard + suspect + confirmed + noPerson)
        context.insert(session)
    }

    private func insertMeasurement(
        into context: ModelContext,
        item: MeasureItem,
        valueMeters: Double?,
        start: SIMD3<Float>,
        end: SIMD3<Float>?,
        source: MeasureSourceKind,
        createdAt: Date
    ) {
        let outcome = MeasurementOutcome(item: item, start: start, end: end, valueMeters: valueMeters)
        let record = MeasurementRecord(outcome: outcome, source: source, createdAt: createdAt)
        context.insert(record)
    }

    private static func makeCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        return calendar
    }

    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }
}

@Suite("VoiceReminderGate")
struct VoiceReminderGateTests {
    @Test("提醒间隔内抑制重复提醒，达到间隔边界后重新允许")
    func throttle() {
        var gate = VoiceReminderGate()
        let t0 = Date(timeIntervalSince1970: 1_000_000)

        let first = gate.consumeConfirmedAbnormal(now: t0, intervalMinutes: 30, voiceEnabled: true)
        #expect(first)
        let withinInterval = gate.consumeConfirmedAbnormal(now: t0.addingTimeInterval(600), intervalMinutes: 30, voiceEnabled: true)
        #expect(!withinInterval)
        let beforeBoundary = gate.consumeConfirmedAbnormal(now: t0.addingTimeInterval(1799), intervalMinutes: 30, voiceEnabled: true)
        #expect(!beforeBoundary)
        let atBoundary = gate.consumeConfirmedAbnormal(now: t0.addingTimeInterval(1800), intervalMinutes: 30, voiceEnabled: true)
        #expect(atBoundary)
        #expect(gate.lastReminderDate == t0.addingTimeInterval(1800))
    }

    @Test("语音关闭不播报；恢复提示仅针对已播报过提醒的异常片段")
    func voiceDisabledAndRecovery() {
        var gate = VoiceReminderGate()
        let t0 = Date(timeIntervalSince1970: 2_000_000)

        let disabled = gate.consumeConfirmedAbnormal(now: t0, intervalMinutes: 30, voiceEnabled: false)
        #expect(!disabled)
        let noRecoveryAfterSilent = gate.consumeRecovered(voiceEnabled: true)
        #expect(!noRecoveryAfterSilent)

        let confirmed = gate.consumeConfirmedAbnormal(now: t0, intervalMinutes: 30, voiceEnabled: true)
        #expect(confirmed)
        let recovery = gate.consumeRecovered(voiceEnabled: true)
        #expect(recovery)
        let duplicateRecovery = gate.consumeRecovered(voiceEnabled: true)
        #expect(!duplicateRecovery)

        // 间隔内被抑制的片段：不播报提醒，也不播报恢复提示
        let suppressed = gate.consumeConfirmedAbnormal(now: t0.addingTimeInterval(60), intervalMinutes: 30, voiceEnabled: true)
        #expect(!suppressed)
        let recoveryForSuppressed = gate.consumeRecovered(voiceEnabled: true)
        #expect(!recoveryForSuppressed)

        gate.reset()
        #expect(gate.lastReminderDate == nil)
        #expect(!gate.activeEpisodeAnnounced)
        let afterReset = gate.consumeConfirmedAbnormal(now: t0.addingTimeInterval(60), intervalMinutes: 30, voiceEnabled: true)
        #expect(afterReset)
    }
}

@Suite("PoseMonitorViewModelReminders")
@MainActor
struct PoseMonitorViewModelReminderTests {
    @Test("监测事件按提醒间隔与文案风格触发语音，关闭语音后不再播报")
    func eventHandling() {
        let settings = AppSettings.shared
        let oldInterval = settings.reminderIntervalMinutes
        let oldStyle = settings.reminderPhraseStyle
        let oldVoice = settings.voiceReminderEnabled
        defer {
            settings.reminderIntervalMinutes = oldInterval
            settings.reminderPhraseStyle = oldStyle
            settings.voiceReminderEnabled = oldVoice
        }
        settings.reminderIntervalMinutes = 30
        settings.reminderPhraseStyle = .humorous
        settings.voiceReminderEnabled = true

        let speech = FakeSpeechPlayer()
        let model = PoseMonitorViewModel(settings: settings, speechPlayer: speech)
        let t0 = Date(timeIntervalSince1970: 3_000_000)
        func episode(_ postureClass: PostureClass) -> AbnormalEpisodeInfo {
            AbnormalEpisodeInfo(
                postureClass: postureClass,
                startedAt: 0,
                confirmedAt: 6,
                endedAt: 8,
                peakAngleDegrees: 20
            )
        }

        // 首次确认异常：播报所选风格提醒；恢复时播报正向反馈
        model.handleEvent(.confirmed(episode(.forwardHead)), now: t0)
        #expect(speech.spoken == [PosturePhrases.reminder(for: .forwardHead, style: .humorous)])
        model.handleEvent(.recovered(episode(.forwardHead)), now: t0.addingTimeInterval(10))
        #expect(speech.spoken.count == 2)
        #expect(speech.spoken[1] == PosturePhrases.recovery(for: .forwardHead, style: .humorous))

        // 提醒间隔内再次确认异常：不播报，也不播报对应恢复提示
        model.handleEvent(.confirmed(episode(.trunkLean)), now: t0.addingTimeInterval(600))
        model.handleEvent(.recovered(episode(.trunkLean)), now: t0.addingTimeInterval(620))
        #expect(speech.spoken.count == 2)

        // 达到间隔边界并切换文案风格后重新播报
        settings.reminderPhraseStyle = .concise
        model.handleEvent(.confirmed(episode(.trunkLean)), now: t0.addingTimeInterval(1800))
        #expect(speech.spoken.count == 3)
        #expect(speech.spoken[2] == PosturePhrases.reminder(for: .trunkLean, style: .concise))

        // 片段因无人/指标丢失/类别切换/校准而收尾时不播报恢复语音
        model.handleEvent(.confirmed(episode(.trunkLean)), now: t0.addingTimeInterval(4000))
        #expect(speech.spoken.count == 4)
        model.handleEvent(.episodeEnded(episode(.trunkLean)), now: t0.addingTimeInterval(4010))
        #expect(speech.spoken.count == 4)
        // 收尾已清除待播报恢复标记，随后即便收到恢复事件也不会补播
        model.handleEvent(.recovered(episode(.trunkLean)), now: t0.addingTimeInterval(4020))
        #expect(speech.spoken.count == 4)

        // 关闭语音提醒后不再播报
        settings.voiceReminderEnabled = false
        model.handleEvent(.confirmed(episode(.forwardHead)), now: t0.addingTimeInterval(8000))
        model.handleEvent(.recovered(episode(.forwardHead)), now: t0.addingTimeInterval(8010))
        #expect(speech.spoken.count == 4)
    }
}

@MainActor
private final class FakeSpeechPlayer: SpeechReminderPlaying {
    private(set) var spoken: [String] = []

    func speak(_ text: String) {
        spoken.append(text)
    }

    func stop() {}
}
