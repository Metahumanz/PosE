# Design

## Context

监测记录（`MonitoringSessionRecord` + `PostureEpisodeRecord`）与环境测量记录（`MeasurementRecord`）已在 SwiftData 本地持久化；Phase 3 需要把这些结构化数据转成确定性统计、可视化页与由语言模型解释的综合报告，并支持可替换的本地/云端模型。

## Goals / Non-Goals

**Goals:**
- 统计数值完全由确定性程序计算；语言模型仅负责理解、总结与解释。
- 真实记录（摄像头 / AR）与模拟记录（演示数据源 / 模拟空间）严格分开统计与生成报告。
- 无人/检测中时段不计入有效监测时长；环境趋势只比较数值，不比较世界坐标。
- 本地 Foundation Models 使用结构化输出；OpenAI 兼容云端接口可配置模型、Base URL、API Key（Keychain）。
- Foundation Models 不可用时统计与其他页面正常工作。

**Non-Goals:**
- 不新增独立聊天页面；不做流式对话。
- 不引入第三方依赖；不默认开启任何网络上传。
- 不持久化 AI 报告历史（报告为当前手动生成结果，重新生成覆盖）。

## Decisions

### 确定性统计（`Domain/InsightsModels.swift`）
- `RecordOrigin`：`camera → real`、`demo → simulated`、`ar → real`、`simulated → simulated`；`video/image` 不参与统计（`init?` 返回 nil）。
- `PostureStatistics.compute(inputs:origin:period:now:calendar:)`：
  - 今日窗口 `[今天 00:00, 明天 00:00)`，对比昨日；近七日窗口 `[今天-6天 00:00, 明天 00:00)`，对比前七日（`[今天-13天, 今天-6天)`）。
  - 按 `startedAt` 归属窗口与自然日分桶（确定性、可测）。
  - `effectiveSeconds = standard + suspect + confirmed`（不含 `noPersonSeconds`）；`abnormalSeconds = suspect + confirmed`；`standardRatio = standard / effective`；`reminderCount = Σ confirmedEpisodeCount`。
  - 趋势：占比变化为百分点差；异常时长/有效时长变化为秒差；仅上一周期有记录（`previousSessionCount > 0`）时提供对比。
- `EnvironmentSummarizer.summarize`：按来源过滤、按 `MeasureItem.allCases` 排序；数值类项目要求 `valueMeters != nil` 才有效，地面基准点有记录即有效；`valueDeltaMeters = latest - previous`；历史仅数值序列（最多 12 条），不携带坐标。

### 分析上下文（`Domain/AnalysisModels.swift`）
- `AnalysisReportContext` 为 Codable 结构，包含来源标识/提示、时间窗口、有效/标准/异常/无人分钟数、参考占比、提醒次数、趋势、每日分桶、环境项目最新/上次/变化/历史（厘米）与记录数。
- `AnalysisReportPrompt` 系统提示要求只依据给定数据、不做医疗诊断、模拟数据必须声明；云端 prompt 额外要求仅返回 `{summary, habitAnalysis, suggestions}` JSON。
- `AnalysisReportContent` 为统一报告结构；`isValid` 要求总结、习惯分析非空且至少一条建议。

### 模型提供者（`Features/AIAnalysis/AnalysisReportProviders.swift`）
- 协议 `AnalysisReportProviding: Sendable`（`providerName` + `generateReport(context:)`）。
- 本地 `LocalFoundationModelProvider`：先检查 `SystemLanguageModel.default.availability`；用 `LanguageModelSession(instructions:)` 与 `@Generable GeneratedAnalysisReport`（summary / habitAnalysis / suggestions）结构化生成。
- 云端 `OpenAICompatibleProvider`：POST `{BaseURL}/chat/completions`（自动去尾部斜杠并补全后缀，校验 http/https 与 host）、`Authorization: Bearer`、`response_format: {"type":"json_object"}`；解析 `choices[0].message.content`，兼容 Markdown 代码块与说明文字包裹的 JSON。
- 错误类型：`modelUnavailable / invalidConfiguration / invalidResponse / network / server(statusCode, message) / emptyReport`，均映射为可读中文描述。

### 配置与隐私
- `KeychainStore`（Security framework，`kSecClassGenericPassword`，service `com.metahumanz.Posture`，account `ai.cloud.apiKey`，`AfterFirstUnlockThisDeviceOnly`）：保存/读取/删除 API Key；`AppSettings.cloudAPIKey` 修改即写入 Keychain，不进入 UserDefaults。
- `SharedDefaults` 保存提醒文案风格、模型来源、Base URL、模型名称；模型来源默认 `.local`，Base URL 与模型名称默认空字符串（不预置端点，需用户显式填写），避免默认产生任何上传。
- 仅结构化统计/测量数值进入 prompt；不包含摄像头画面、关键点或 AR 世界坐标。

### 提醒文案风格（`Core/SpeechReminder.swift`）
- `ReminderStyle`：gentle / strict / humorous / concise（温柔 / 严厉 / 幽默 / 简洁）；`PosturePhrases.reminder(for:style:)` 与 `recovery(for:style:)` 四套文案；`PoseMonitorViewModel` 触发语音时传入 `settings.reminderPhraseStyle`。

### UI（`Features/AIAnalysis/AIAnalysisScreen.swift`、`Features/Settings/SettingsScreen.swift`）
- `AIAnalysisViewModel`：持有 `@Query` 转换后的 `SessionStatInput` / `MeasurementStatInput`；`origin`/`period` 变化重算并清空旧报告；`generateBlocker(settings:)` 给出不可生成原因（无数据、本地不可用、云端未配置）；`generate` 手动生成/重新生成，可注入 provider 以便测试。
- 统计页使用 Swift Charts：七日/今日柱状图（参考姿态 vs 异常姿态，按分钟）；环境项目历史 ≥ 2 条时展示迷你折线图。
- 设置页：文案风格分段选择 + 示例；云端配置（Base URL、模型名称、SecureField API Key、Keychain 状态、配置校验提示、隐私说明）。

## Risks / Trade-offs

- 跨午夜会话按 `startedAt` 归属单日（简化且可测）；对短时会话影响可忽略。
- 本地 Foundation Models 在模拟器不可用：真实结构化输出待真机验证；模拟器通过确定性统计 + 云端 URLProtocol 单测 + ViewModel 注入 provider 单测覆盖业务逻辑。
- 云端模型真实服务（如同济 DeepSeek）需要用户自行配置 Base URL / 模型 / API Key；本轮以 URLProtocol 验证协议、请求格式与响应解析，不进行真实网络调用。
- 报告不持久化，切换来源/周期或记录变化后清空，避免展示与当前统计不一致的旧报告。
