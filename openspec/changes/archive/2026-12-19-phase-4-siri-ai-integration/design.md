# Design

## Context

工程基于 Xcode 27.2 / iOS 27.2 SDK（`xcodebuild -version` 27.2 / SDK 27.2），AppIntents 框架接口中不存在 `ToolIntent` / `@AppIntent(.tool)` / App Skill 符号。用户要求在 27.2 下先完成可独立开发测试的 Intent 业务逻辑与兼容实现，27.3 专属接口与真机 Siri 联调留待升级，不阻塞项目。

## Goals / Non-Goals

**Goals:**
- 全部 Intent 复用现有 SwiftData 记录、确定性统计与环境摘要、AppSettings/SharedDefaults 与 AppRouter，不新增并行业务状态。
- 默认查询真实记录，显式支持模拟记录且返回明确来源标注。
- 结构化参数（AppEnum）与中文描述，便于升级后直接被 Siri AI 工具发现与调用。
- 开始/结束监测与打开测量通过 App 页面衔接既有流程（权限、校准、会话持久化）。
- 提醒间隔实际生效并通过测试验证。
- 保留并扩展 App Shortcuts；提供 App Skill 兼容的综合摘要 Intent。

**Non-Goals:**
- 不在 27.2 SDK 下伪造 27.3 API 或引入第三方依赖。
- 不增加独立对话界面或无关业务。

## Decisions

### 共享存储与页面衔接
- `PostureStore.shared` 提供唯一 `ModelContainer`，`PostureApp` 使用 `.modelContainer(PostureStore.shared)`；Intent 查询通过 `PostureStore.shared.mainContext` 读取；单元测试通过传入内存 `ModelContext` 避免触碰磁盘存储。
- `MonitorCommand`（带 UUID 的一次性指令）放在 `AppRouter.monitorCommand`；`StartMonitoringIntent` / `StopMonitoringIntent` 设置 `openAppWhenRun = true`，`AppRouter` 选中 `.monitor` 并生成指令；`PostureMonitorScreen` 在 `.task` 与 `.onChange(of: router.monitorCommand)` 消费指令并调用既有 `model.start/stop`，处理完成后清除指令。启动时若存在 `.stop` 指令，跳过一次性的自动开始，避免空会话。
- `OpenEnvironmentMeasureIntent` 选中 `.measure`，复用测量页默认模式（真机 AR / 模拟器模拟空间）。

### Siri 查询模型（`Domain/IntentQueryModels.swift`）
- `PostureStatsQueryPeriod`：`today` / `yesterday` / `last7Days`；`yesterday` 复用 `AnalysisPeriod.today` 并以昨日为 `now` 计算（窗口=昨日全天，对比=前日）；`comparisonLabel` 随范围输出“较昨日/较前日/较前七日”。
- `SiriSummaryFormatter`：
  - 姿态：有效监测时长、参考姿态占比、异常时长、提醒次数 + 趋势或无对比说明；无记录时如实说明。
  - 测量：按项目返回最新数值（厘米）、记录时间、较上次数值差、有效记录次数；地面基准点无数值；无记录如实说明。
  - 综合摘要：姿态部分 + 环境各项目最新值（含较上次变化），空环境说明“暂无环境测量记录”。
  - 来源前缀：真实记录 / 模拟记录（演示数据，非真实使用情况）；测量来源前缀：真实记录（AR 测量）/ 模拟记录（演示数据，非真实 AR 测量）。

### Intent 服务（`Features/Siri/SiriIntentServices.swift`）
- `PostureIntentService`（@MainActor）：读取 `MonitoringSessionRecord` / `MeasurementRecord`，复用 `statInput` 适配、`PostureStatistics.compute`、`EnvironmentSummarizer.summarize` 与 `SiriSummaryFormatter`。
- `ReminderSettingsService`（@MainActor）：间隔钳制 1–120 并写入 `AppSettings`（同步 SharedDefaults）；文案风格与语音开关直接写 `AppSettings`；`currentSummary` 输出当前设置。
- AppEnum 扩展：`RecordOrigin`、`MeasureItem`、`PostureStatsQueryPeriod`、`ReminderStyle` 提供中文 `DisplayRepresentation`；复用领域枚举避免参数映射漂移。

### 提醒间隔生效（`Core/SpeechReminder.swift`）
- `VoiceReminderGate`：
  - `consumeConfirmedAbnormal(now:intervalMinutes:voiceEnabled:)`：语音关闭或距上次播报不足间隔 → 返回 false 且标记本片段未播报；否则记录时间、标记已播报并返回 true。
  - `consumeRecovered(voiceEnabled:)`：仅当本片段已播报且语音开启时返回 true，并清除标记。
- `PoseMonitorViewModel` 持有 `VoiceReminderGate`，在 `start`/`stop` 重置；新增内部 `handleEvent(_:now:)` 统一处理 `.confirmed` / `.recovered`：持久化异常片段 + 按门控播报所选风格文案。帧处理循环调用 `handleEvent(event)`。

### Intents 与 App Shortcuts（`Features/Siri/PostureIntents.swift`）
- 参数结构化：`QueryPostureStatsIntent(period, origin)`、`QueryLatestMeasurementIntent(item, origin)`、`SummarizeWorkplaceIntent(period, origin)` 均使用 AppEnum 参数与默认值（今日/近七日、真实记录、桌面高度）；`SetReminderIntervalIntent(minutes)`、`SetReminderStyleIntent(style)`、`SetVoiceReminderIntent(enabled)`。
- 所有 Intent 提供中文标题、`IntentDescription` 与参数描述，并给出 `parameterSummary`。
- App Shortcuts 共 9 项：开始监测、结束监测、查询姿态统计、查询环境测量、综合摘要、打开环境测量、查询最近坐姿状态（兼容）、设置提醒间隔、设置提醒文案风格。

### 27.3 待升级项
- 升级到 Xcode 27.3 / iOS 27.3 SDK 后：为适合的查询/设置/综合摘要 Intent 添加 `@AppIntent(.tool)` 或 `ToolIntent` 工具元数据，将 `SummarizeWorkplaceIntent` 注册为 App Skill，并在已启用新版 Siri AI 的 iPhone 15 Pro 上联调自然语言调用。

## Risks / Trade-offs

- 模拟器无法验证 Siri 语音唤起；Intent 业务逻辑通过服务层与默认参数测试覆盖，App Shortcuts 注册通过编译与数量断言覆盖。
- 引导用户设置“提醒间隔”语义为最小播报间隔；首次确认异常始终播报（若开启语音），恢复提示仅针对已播报片段，与既有语音提醒场景兼容。
- 昨日统计以“昨日为基准日”复用现有 compute，无需改动 Phase 3 统计逻辑与界面。
