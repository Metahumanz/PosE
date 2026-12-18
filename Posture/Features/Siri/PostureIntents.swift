import AppIntents
import Foundation

struct StartMonitoringIntent: AppIntent {
    static let title: LocalizedStringResource = "开始姿态监测"
    static let description = IntentDescription("打开 Posture 并进入姿态监测页面。")
    static var openAppWhenRun: Bool { true }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            AppRouter.shared.selectedTab = .monitor
        }
        return .result(dialog: "已打开姿态监测。")
    }
}

struct QueryPostureStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "查询坐姿状态"
    static let description = IntentDescription("查询最近一次坐姿监测结果、最近测距结果与提醒间隔设置。")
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

struct SetReminderIntervalIntent: AppIntent {
    static let title: LocalizedStringResource = "设置坐姿提醒间隔"
    static let description = IntentDescription("设置坐姿提醒的间隔分钟数，单位为分钟，范围 1 到 120。")
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "分钟数", description: "提醒间隔，单位为分钟，范围 1 到 120", default: 30)
    var minutes: Int

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let clamped = min(max(minutes, 1), 120)
        await MainActor.run {
            AppSettings.shared.reminderIntervalMinutes = clamped
        }
        return .result(dialog: "坐姿提醒间隔已设置为 \(clamped) 分钟。")
    }
}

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
    }

    static var shortcutTileColor: ShortcutTileColor { .orange }
}
