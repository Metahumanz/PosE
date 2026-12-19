# Proposal

## Why

Phase 1–3 已完成监测、测量、确定性统计与智能分析，但 Siri 入口仅覆盖开始监测、最近状态查询与提醒间隔设置，缺少结束监测、今日/昨日/近七日统计查询、按项目查询测量结果、提醒文案风格与语音开关修改、打开 AR 测量以及组合摘要能力；同时核对发现“提醒间隔”此前只保存与展示、未实际影响语音提醒频率。

当前环境为 Xcode 27.2 / iOS 27.2 SDK，不包含 iOS 27.3 的 ToolIntent / `@AppIntent(.tool)` 与 App Skill API。因此本轮先完成所有可独立开发、编译与测试的 Intent 业务逻辑及兼容实现（完整中文标题/描述/结构化 AppEnum 参数/参数说明/App Shortcuts），将 27.3 工具标注与新版 Siri 真机联调留待升级后完成。

## What Changes

- 共享存储与路由：
  - 新增 `PostureStore.shared`，App 与 App Intents 共用同一 SwiftData 容器。
  - `AppRouter` 新增一次性监测指令（开始/结束）与打开环境测量方法；`PostureMonitorScreen` 消费指令并调用现有 `PoseMonitorViewModel.start/stop`，衔接摄像头权限、校准、提醒与会话持久化。
- 让提醒间隔实际生效：
  - 新增 `VoiceReminderGate`：两次确认异常的语音提醒至少间隔“提醒间隔”分钟；间隔内抑制播报；恢复提示仅在本次异常片段实际播报过提醒且语音开启时播报。
  - `PoseMonitorViewModel` 统一通过 `handleEvent(_:now:)` 处理状态机事件，复用 `reminderIntervalMinutes`、`voiceReminderEnabled`、`reminderPhraseStyle`。
- Siri 查询与格式化（确定性，复用 Phase 3 统计与环境摘要）：
  - `PostureStatsQueryPeriod`（今日/昨日/近七日，昨日以昨日为基准日单日窗口计算并对比前日）。
  - `SiriSummaryFormatter` 生成姿态统计、环境测量、综合摘要文案，历史记录默认真实来源，显式模拟来源时明确标注演示数据。
  - `PostureIntentService` 从共享 SwiftData 读取记录并映射为存储无关的统计输入，调用 `PostureStatistics` / `EnvironmentSummarizer`。
  - `ReminderSettingsService` 复用 `AppSettings` / `SharedDefaults` 修改间隔（1–120 钳制）、文案风格与语音开关。
- App Intents（全部标准 `AppIntent`，中文标题/描述/参数说明与 `parameterSummary`）：
  - `StartMonitoringIntent`（升级语义：打开监测页并开始）
  - `StopMonitoringIntent`（打开监测页并结束当前会话）
  - `QueryPostureStatsIntent`（period/origin 参数）
  - `QueryLatestMeasurementIntent`（item/origin 参数，5 类测量项目）
  - `SetReminderIntervalIntent`（保留并更新说明与钳制逻辑）、`SetReminderStyleIntent`、`SetVoiceReminderIntent`
  - `OpenEnvironmentMeasureIntent`
  - `QueryPostureStatusIntent`（保留兼容）
  - `SummarizeWorkplaceIntent`（App Skill 兼容实现：组合姿态统计与环境测量生成综合摘要）
- App Shortcuts：保留原有 3 个入口，新增结束监测、查询姿态统计、查询环境测量、综合摘要、打开环境测量、设置提醒风格，共 9 个。
- AppEnum 复用领域枚举：`RecordOrigin`、`MeasureItem`、`PostureStatsQueryPeriod`、`ReminderStyle` 提供中文展示名与说明。
- 测试：Intent 服务（今日/昨日/近七日、来源隔离、无记录、测量项目、综合摘要、设置钳制与持久化、路由指令）、Intent 默认参数与 App Shortcuts 数量、`VoiceReminderGate` 与 ViewModel 事件节流/文案风格集成测试；既有全部单元与 UI 测试回归。

## Capabilities

### Modified Capabilities

- `siri-integration`：扩展开始/结束监测、姿态统计摘要查询、环境测量项目查询、提醒设置修改、打开 AR 测量、综合摘要与 App Shortcuts；保留 Siri AI 工具要求（27.3 专属接口待升级）。
- `posture-monitoring`：语音提醒增加提醒间隔节流与恢复提示对应规则。

## Impact

- 代码：`Posture/Core/Persistence/PostureStore.swift`、`Posture/Core/AppRouter.swift`、`Posture/Core/SpeechReminder.swift`、`Posture/Domain/IntentQueryModels.swift`、`Posture/Features/Siri/{SiriIntentServices,PostureIntents}.swift`、`Posture/Features/PostureMonitor/{PoseMonitorViewModel,PostureMonitorScreen}.swift`、`Posture/App/PostureApp.swift`。
- 测试：`PostureTests/SiriIntentServiceTests.swift`。
- 未升级项（不阻塞）：iOS 27.3 `ToolIntent` / `@AppIntent(.tool)` 工具标注、App Skill 正式注册、真机 Siri AI 自然语言调用联调。
