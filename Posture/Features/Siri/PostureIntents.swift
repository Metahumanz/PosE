import AppIntents
import Foundation

// 说明：当前工程使用 Xcode 27.3 / iOS 27.3 SDK 编译，但最低部署版本为 iOS 27.0（模拟器运行时为 iOS 27.0）。
// 查询、设置与综合摘要类 Intent 通过下方 iOS 27.3 可用性受限的 `ToolIntent` 扩展暴露为 Siri AI Tool；
// 这与 `@AppIntent(.tool)` 宏展开的一致性相同，同时不影响 iOS 27.0 上 App Shortcuts 的可用性。
// 当前 SDK 未提供公开的 App Skill 注册 API，因此不将任何 Intent 宣称为 App Skill。

// MARK: - 开始 / 结束监测（需要摄像头，打开 App 并衔接现有监测流程）

struct StartMonitoringIntent: AppIntent {
    static let title: LocalizedStringResource = "开始坐姿监测"
    static let description = IntentDescription("打开 Posture 并进入姿态监测页面，按当前输入源开始坐姿监测；使用摄像头时会请求权限并衔接现有校准、提醒与会话记录流程。")
    static var openAppWhenRun: Bool { true }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            AppRouter.shared.openMonitoringAndStart()
        }
        return .result(dialog: "已打开姿态监测并开始监测。")
    }
}

struct StopMonitoringIntent: AppIntent {
    static let title: LocalizedStringResource = "结束坐姿监测"
    static let description = IntentDescription("打开 Posture 并结束当前正在进行的坐姿监测会话，本次会话的统计与异常片段会按现有流程保存到本机。")
    static var openAppWhenRun: Bool { true }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            AppRouter.shared.openMonitoringAndStop()
        }
        return .result(dialog: "已结束坐姿监测（如正在监测，会话记录已保存到本机）。")
    }
}

// MARK: - 查询姿态统计摘要

struct QueryPostureStatsIntent: AppIntent {
    static let title: LocalizedStringResource = "查询姿态统计摘要"
    static let description = IntentDescription("查询今日、昨日或近七日的坐姿监测统计摘要：有效监测时长、参考姿态占比、异常时长、提醒次数与变化趋势。默认查询真实记录，可显式指定模拟记录；结果会明确标注数据来源。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "时间范围", description: "统计时间范围：今日、昨日或近七日，默认为今日。", default: .today)
    var period: PostureStatsQueryPeriod

    @Parameter(title: "记录来源", description: "统计数据来源：真实记录（摄像头监测）或模拟记录（场景回放 / 合成骨架）。默认为真实记录；模拟记录会在结果中明确说明非真实使用情况。", default: .real)
    var origin: RecordOrigin

    static var parameterSummary: some ParameterSummary {
        Summary("查询 \(\.$period) 的 \(\.$origin) 姿态统计摘要")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let dialog = try await MainActor.run {
            let context = PostureStore.shared.mainContext
            return try PostureIntentService.postureStatsDialog(period: period, origin: origin, context: context)
        }
        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }
}

/// 兼容旧版短语：查询最近一次姿态状态、最近测距与提醒间隔设置。
struct QueryPostureStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "查询最近坐姿状态"
    static let description = IntentDescription("查询最近一次坐姿监测状态、最近测距结果与当前提醒间隔设置。")
    static var openAppWhenRun: Bool { false }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let snapshot = SharedDefaults.latestSnapshot
        let interval = SharedDefaults.reminderIntervalMinutes
        let measurement = SharedDefaults.latestMeasurementMeters

        var parts: [String] = []

        if let snapshot {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.dateFormat = "HH:mm:ss"
            var line = "最近一次监测（\(formatter.string(from: snapshot.date))）为\(snapshot.state.displayName)"
            if let angle = snapshot.trunkAngleDegrees {
                line += String(format: "，躯干倾斜约 %.0f 度", angle)
            }
            line += "，检测到 \(snapshot.jointCount) 个关键点。"
            parts.append(line)
        } else {
            parts.append("还没有坐姿监测记录。")
        }

        if let measurement {
            parts.append(String(format: "最近一次测距为 %.1f 厘米。", measurement * 100))
        }

        parts.append("坐姿提醒间隔为 \(interval) 分钟。")
        return .result(dialog: IntentDialog("\(parts.joined(separator: ""))"))
    }
}

// MARK: - 按测量项目查询最新环境测量结果

struct QueryLatestMeasurementIntent: AppIntent {
    static let title: LocalizedStringResource = "查询最新环境测量结果"
    static let description = IntentDescription("按测量项目查询最新环境测量结果及较上次的数值变化，支持桌面高度、座椅高度、显示器相对桌面高度、坐姿位置到显示器水平距离与地面基准点。默认查询真实记录（AR 测量），可显式指定模拟记录。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "测量项目", description: "要查询的环境测量项目，例如桌面高度、座椅高度、显示器相对桌面高度、坐姿位置到显示器水平距离或地面基准点。", default: .deskHeight)
    var item: MeasureItem

    @Parameter(title: "记录来源", description: "测量数据来源：真实记录（AR 测量）或模拟记录（照片模拟空间）。默认为真实记录；模拟记录会在结果中明确说明非真实 AR 测量。", default: .real)
    var origin: RecordOrigin

    static var parameterSummary: some ParameterSummary {
        Summary("查询 \(\.$origin) 的 \(\.$item) 最新测量结果")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let dialog = try await MainActor.run {
            let context = PostureStore.shared.mainContext
            return try PostureIntentService.measurementDialog(item: item, origin: origin, context: context)
        }
        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }
}

// MARK: - 修改提醒设置

struct SetReminderIntervalIntent: AppIntent {
    static let title: LocalizedStringResource = "设置坐姿提醒间隔"
    static let description = IntentDescription("设置坐姿语音提醒的最小间隔分钟数（1 到 120 分钟）。设置后两次确认异常的语音提醒至少间隔该时长；恢复提示仅在本次异常片段已播报过提醒时播报。超出范围会自动限制到 1 或 120。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "分钟数", description: "提醒间隔，单位为分钟，范围 1 到 120；超出范围会限制到 1 或 120。", default: 30)
    var minutes: Int

    static var parameterSummary: some ParameterSummary {
        Summary("将坐姿提醒间隔设为 \(\.$minutes) 分钟")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let clamped = await MainActor.run {
            ReminderSettingsService.setInterval(minutes)
        }
        return .result(dialog: "坐姿提醒间隔已设置为 \(clamped) 分钟，设置已保存。")
    }
}

struct SetReminderStyleIntent: AppIntent {
    static let title: LocalizedStringResource = "设置语音提醒文案风格"
    static let description = IntentDescription("设置坐姿语音提醒的文案风格，可选温柔、严厉、幽默或简洁。设置立即保存并用于后续语音提醒与恢复提示。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "文案风格", description: "语音提醒文案风格：温柔、严厉、幽默或简洁。", default: .gentle)
    var style: ReminderStyle

    static var parameterSummary: some ParameterSummary {
        Summary("将语音提醒文案风格设为 \(\.$style)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = await MainActor.run { () -> (ReminderStyle, String) in
            let applied = ReminderSettingsService.setStyle(style)
            let sample = PosturePhrases.reminder(for: .forwardHead, style: applied)
            return (applied, sample)
        }
        return .result(dialog: "语音提醒文案风格已设置为\(result.0.title)。示例：\(result.1)")
    }
}

struct SetVoiceReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "开启或关闭语音提醒"
    static let description = IntentDescription("开启或关闭坐姿异常时的语音提醒；关闭后姿态状态机与监测记录仍正常运行，只是不播报语音。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "是否开启语音提醒", description: "true 表示开启语音提醒，false 表示关闭语音提醒。", default: true)
    var enabled: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("将坐姿语音提醒设为 \(\.$enabled)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let applied = await MainActor.run {
            ReminderSettingsService.setVoiceEnabled(enabled)
        }
        return .result(dialog: applied ? "坐姿语音提醒已开启。" : "坐姿语音提醒已关闭，姿态监测与记录仍会正常运行。")
    }
}

// MARK: - 打开 AR 环境测量

struct OpenEnvironmentMeasureIntent: AppIntent {
    static let title: LocalizedStringResource = "打开 AR 环境测量"
    static let description = IntentDescription("打开 Posture 并进入环境测量页面；支持 ARKit 的真机默认进入 AR 测量，模拟器或不支持 ARKit 的环境显示并标识模拟空间数据源。")
    static var openAppWhenRun: Bool { true }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            AppRouter.shared.openEnvironmentMeasure()
        }
        return .result(dialog: "已打开环境测量。")
    }
}

// MARK: - 综合摘要（组合姿态统计与工作环境数据的查询 Intent；iOS 27.3 起同时暴露为 Siri AI Tool，非 App Skill）

struct SummarizeWorkplaceIntent: AppIntent {
    static let title: LocalizedStringResource = "生成姿态与环境综合摘要"
    static let description = IntentDescription("组合查询姿态统计摘要与环境测量最新结果，生成一份综合摘要：包含有效监测时长、参考姿态占比、异常时长、提醒次数、趋势，以及桌面高度、座椅高度、显示器相对桌面高度、坐姿距离等环境测量数值。默认查询真实记录与近七日，可显式指定时间范围与模拟记录；结果明确区分来源。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "时间范围", description: "姿态统计时间范围：今日、昨日或近七日，默认为近七日。", default: .last7Days)
    var period: PostureStatsQueryPeriod

    @Parameter(title: "记录来源", description: "数据来源：真实记录或模拟记录。默认为真实记录；模拟记录会在综合摘要中明确标注为演示数据。", default: .real)
    var origin: RecordOrigin

    static var parameterSummary: some ParameterSummary {
        Summary("生成 \(\.$period) \(\.$origin) 的姿态与环境综合摘要")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let dialog = try await MainActor.run {
            let context = PostureStore.shared.mainContext
            return try PostureIntentService.combinedSummary(period: period, origin: origin, context: context)
        }
        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }
}

// MARK: - iOS 27.3 Siri AI Tools

// 查询、设置与综合摘要类 Intent 在 iOS 27.3 及以上系统中暴露为 Siri AI Tool。
// 开始/结束监测与打开测量需要打开 App 并衔接界面，仍保留为普通 App Intent 与 App Shortcut。
@available(iOS 27.3, *)
extension QueryPostureStatsIntent: ToolIntent {}

@available(iOS 27.3, *)
extension QueryPostureStatusIntent: ToolIntent {}

@available(iOS 27.3, *)
extension QueryLatestMeasurementIntent: ToolIntent {}

@available(iOS 27.3, *)
extension SummarizeWorkplaceIntent: ToolIntent {}

@available(iOS 27.3, *)
extension SetReminderIntervalIntent: ToolIntent {}

@available(iOS 27.3, *)
extension SetReminderStyleIntent: ToolIntent {}

@available(iOS 27.3, *)
extension SetVoiceReminderIntent: ToolIntent {}

// MARK: - App Shortcuts（保留系统快捷指令入口）

struct PostureShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartMonitoringIntent(),
            phrases: [
                "用 \(.applicationName) 开始监测坐姿",
                "在 \(.applicationName) 里开始姿态监测"
            ],
            shortTitle: "开始姿态监测",
            systemImageName: "camera.viewfinder"
        )
        AppShortcut(
            intent: StopMonitoringIntent(),
            phrases: [
                "用 \(.applicationName) 结束坐姿监测",
                "用 \(.applicationName) 停止姿态监测"
            ],
            shortTitle: "结束姿态监测",
            systemImageName: "stop.circle"
        )
        AppShortcut(
            intent: QueryPostureStatsIntent(),
            phrases: [
                "用 \(.applicationName) 查询姿态统计摘要",
                "用 \(.applicationName) 看看今日坐姿统计"
            ],
            shortTitle: "查询姿态统计",
            systemImageName: "chart.bar"
        )
        AppShortcut(
            intent: QueryLatestMeasurementIntent(),
            phrases: [
                "用 \(.applicationName) 查询桌面高度测量",
                "用 \(.applicationName) 看看最新环境测量结果"
            ],
            shortTitle: "查询环境测量",
            systemImageName: "ruler"
        )
        AppShortcut(
            intent: SummarizeWorkplaceIntent(),
            phrases: [
                "用 \(.applicationName) 生成姿态与环境综合摘要",
                "用 \(.applicationName) 总结我的坐姿和工作环境"
            ],
            shortTitle: "姿态与环境综合摘要",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: OpenEnvironmentMeasureIntent(),
            phrases: [
                "用 \(.applicationName) 打开环境测量",
                "用 \(.applicationName) 开始 AR 测量"
            ],
            shortTitle: "打开环境测量",
            systemImageName: "arkit"
        )
        AppShortcut(
            intent: QueryPostureStatusIntent(),
            phrases: [
                "用 \(.applicationName) 查询坐姿状态",
                "用 \(.applicationName) 看看最近的坐姿"
            ],
            shortTitle: "查询坐姿状态",
            systemImageName: "figure.seated.side"
        )
        AppShortcut(
            intent: SetReminderIntervalIntent(),
            phrases: [
                "用 \(.applicationName) 设置坐姿提醒间隔"
            ],
            shortTitle: "设置提醒间隔",
            systemImageName: "bell.badge"
        )
        AppShortcut(
            intent: SetReminderStyleIntent(),
            phrases: [
                "用 \(.applicationName) 设置提醒文案风格",
                "用 \(.applicationName) 切换语音提醒风格"
            ],
            shortTitle: "设置提醒风格",
            systemImageName: "text.bubble"
        )
    }

    static var shortcutTileColor: ShortcutTileColor { .orange }
}
