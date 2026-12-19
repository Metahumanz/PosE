# Proposal

## Why

Phase 1/2 已持久化监测会话（含各状态实际持续时长）与环境测量记录，但尚无可视化统计、趋势对比与环境摘要，Phase 0 的 Foundation Models 分析仅发送最近一次快照且为非结构化文本，云端模型接口未实际接入，提醒文案只有一种语气。

## What Changes

- 新增确定性统计领域层（`InsightsModels.swift`）：按今日 / 近七日、真实 / 模拟记录分开统计有效监测时长、参考姿态占比、异常时长、提醒次数、变化趋势（今日较昨日、近七日较前七日）与七日分桶；无人时段不计入有效监测时长。环境摘要输出各测量项目最新有效记录与数值历史变化（不比较世界坐标）。
- 新增分析上下文与模型接口数据结构（`AnalysisModels.swift`）：结构化 JSON 上下文（仅统计与测量数值，无画面/坐标）、报告内容（总结 / 习惯分析 / 建议）、OpenAI 兼容云端配置与 Base URL 校验。
- 模型提供者（`AnalysisReportProviders.swift`）：
  - 本地：Apple Foundation Models，`@Generable` 结构化输出。
  - 云端：OpenAI 兼容 `/chat/completions`（可配置模型、Base URL、API Key），发送结构化上下文并要求 JSON 报告，解析兼容代码块包裹；错误分类为配置 / 网络 / 服务端 / 解析 / 空报告。
- 配置与提醒：
  - `KeychainStore` 保存云端 API Key（不写入 UserDefaults 或仓库）。
  - `AppSettings`/`SharedDefaults` 增加模型来源、Base URL、模型名称与提醒文案风格；云端默认关闭且默认不预置端点与模型。
  - 提醒文案新增温柔、严厉、幽默、简洁四种风格并接入监测语音提醒。
- UI：
  - 智能分析页重构：统计范围（来源/周期）切换与来源标识、统计卡片、趋势、Swift Charts 每日柱状图、环境摘要（最新值/较上次/迷你折线图）、模型来源选择、生成/重新生成按钮、不可用与未配置提示、结构化报告展示。
  - 设置页增加提醒文案风格选择与示例、云端模型配置（Base URL、模型名称、SecureField API Key、Keychain 状态与校验提示）。
- 测试：统计/环境摘要/上下文/格式化与文案风格单测、云端 provider（URLProtocol 模拟）与 Keychain 单测、ViewModel 流程单测、模拟器 UI 测试（来源切换、周期切换、设置文案风格）与截图核对。

## Capabilities

### Modified Capabilities

- `feedback-insights`：统计报告与趋势、环境摘要、结构化 AI 综合分析（本地/云端）、Keychain 云端配置、提醒文案风格。

### New Capabilities

无。

## Impact

- 代码：`Posture/Domain/{InsightsModels,AnalysisModels}.swift`、`Posture/Core/KeychainStore.swift`、`Posture/Core/Persistence/InsightsRecordAdapters.swift`、`Posture/Features/AIAnalysis/*`、`Posture/Core/{AppSettings,SharedDefaults,SpeechReminder}.swift`、`Posture/Features/Settings/SettingsScreen.swift`、`Posture/Features/PostureMonitor/PoseMonitorViewModel.swift`。
- 测试：`PostureTests/{InsightsStatisticsTests,AnalysisProvidersTests,AIAnalysisViewModelTests}.swift`、`PostureUITests/AnalysisScreenUITests.swift`。
- 无第三方依赖；云端为可选显式配置，本地模型不可用时统计与其他功能正常运行。真实 Foundation Models 结构化生成与云端真实服务调用待真机/用户配置验证。
