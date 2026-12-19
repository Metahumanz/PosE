import Foundation
import Observation

/// 由 App Intents 或外部入口发给监测页的一次性指令，保证重复调用也能触发。
struct MonitorCommand: Equatable, Sendable {
    enum Action: Equatable, Sendable {
        case start
        case stop
    }

    let id: UUID
    let action: Action

    init(action: Action, id: UUID = UUID()) {
        self.action = action
        self.id = id
    }
}

@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    enum Tab: Hashable {
        case monitor
        case measure
        case analysis
        case settings
    }

    var selectedTab: Tab = .monitor
    private(set) var monitorCommand: MonitorCommand?

    private init() {}

    /// 开始监测：打开监测页并通知监测页开始现有监测流程。
    func openMonitoringAndStart() {
        selectedTab = .monitor
        monitorCommand = MonitorCommand(action: .start)
    }

    /// 结束监测：打开监测页并通知监测页结束当前会话（持久化由现有记录器完成）。
    func openMonitoringAndStop() {
        selectedTab = .monitor
        monitorCommand = MonitorCommand(action: .stop)
    }

    /// 打开环境测量页；真机默认 AR，模拟器/不支持 ARKit 时显示模拟空间。
    func openEnvironmentMeasure() {
        selectedTab = .measure
    }

    func consumeMonitorCommand(_ id: UUID) {
        guard monitorCommand?.id == id else { return }
        monitorCommand = nil
    }
}
