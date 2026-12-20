# Posture 项目基线

原生 iOS 个人坐姿及工作环境管理应用（应用名称 Posture，保持现有正式名称不变）。目标是在 iPhone 真机上用 Apple 原生框架完成「实时坐姿监测 + AR 工作环境测量 + 智能反馈 + Siri AI 集成」。

## 产品范围

| 能力域 | 说明 | 对应 Spec |
| --- | --- | --- |
| 姿态监测 | 前置摄像头实时人体关键点、个人校准、异常姿态判定、语音提醒；真实连续动作场景回放（视频 + macOS Vision 关键点同步）与保留的合成骨架测试数据源 | `openspec/specs/posture-monitoring/spec.md` |
| 环境测量 | ARKit 空间追踪、表面取点、两点三维距离测量；真实办公照片 + 模拟测点的照片模拟空间 | `openspec/specs/environment-measurement/spec.md` |
| 智能反馈 | 今日/近七日确定性统计与 Swift Charts 可视化、环境摘要、提醒设置（间隔与温柔/严厉/幽默/简洁文案风格）、Foundation Models 端侧结构化分析、OpenAI 兼容云端模型（Keychain 配置） | `openspec/specs/feedback-insights/spec.md` |
| Siri 集成 | 开始/结束监测、今日/昨日/近七日姿态统计查询、按项目查询环境测量、提醒设置修改（间隔/文案风格/语音开关）、打开 AR 测量、综合摘要（组合查询 Intent，非 App Skill）、9 项 App Shortcuts；查询/设置/综合摘要类 Intent 在 iOS 27.3 起通过 `ToolIntent` 暴露为 Siri AI Tool | `openspec/specs/siri-integration/spec.md` |

约束：本地优先，摄像头画面默认不上传云端；只用 Apple 原生框架，不引入第三方依赖；不过度设计，按 Phase 增量交付。

## 技术架构

- 语言与工程：Swift 6（Swift 6 language mode）、SwiftUI、Swift Observation（UI 侧 `@MainActor @Observable`）、SwiftData（Phase 2 引入）、XcodeGen 管理工程文件。
- 模块划分（代码目录对应）：
  - `Posture/App`：App 入口（注入 SwiftData 容器）、4 个 Tab 的根视图（监测 / 测量 / 分析 / 设置）。
  - `Posture/Domain`：与 UI/摄像头无关的纯逻辑——`PoseFrame`、`PostureClassifier`（分类/指标/阈值/校准结构）、`CalibrationCollector`、`PostureStateMachine`、`DemoPoseFactory`、`ReplayScene`（内置场景目录与关键点时间序列解码）、`MeasurementModels`、`InsightsModels`（来源分离统计/趋势/环境摘要/格式化）、`AnalysisModels`（结构化上下文/提示词/报告/云端配置）。
  - `Posture/Core`：`AppRouter`、`AppSettings`（UserDefaults 持久化 + Observation + Keychain API Key）、`SharedDefaults`（与 App Intent 共享的轻量数据）、`PostureModels`、`KeychainStore`、`SpeechReminder`（AVSpeechSynthesizer + 四种文案风格）、`Persistence/`（SwiftData 会话、异常片段、测量记录模型与记录器及统计适配）。
  - `Posture/Features/PostureMonitor`：输入源 `PoseFrameSource`（`CameraPoseFrameSource`、`DemoPoseFrameSource`、`ReplayPoseFrameSource`）、`PoseDetectionService`（Vision 适配层）、`VideoPoseProcessor`（录制视频离线逐帧）、`PoseMonitorViewModel`、`PostureMonitorScreen`、`ReplayVideoView`、历史记录页、预览与骨架叠加视图（支持 fill/fit 映射）。
  - `Posture/Features/EnvironmentMeasure`：`EnvironmentMeasureViewModel`（模式/项目/会话/保存）、`ARMeasureContainer`（RealityKit `ARView` + ARKit raycast，受控点位渲染）、`SimulatedSpaceView`（真实办公照片 + 照片锚点模拟测点，保留点选/连线）、`EnvironmentMeasureScreen`、`MeasurementHistoryView`；领域逻辑在 `Posture/Domain/MeasurementModels.swift`，持久化在 `Posture/Core/Persistence/MeasurementRecord.swift`。
  - `Posture/Resources/Scenes` 与 `Scripts`：`office_desk`（Pexels #5271737，默认场景，髋部遮挡时仅评估头颈）/`bench_phone`/`slouch_recline` 真实视频与 `.pose.json`（仅时间戳与关键点）、`CREDITS.txt`；`Scripts/preprocess_replay_scene.{swift,sh}` 在 macOS 复用生产 Vision 代码生成关键点序列（保留肩+头或肩+髋至少一个维度可评估的帧）；真实办公照片资产 `OfficeScenePhoto`。
  - `Posture/Features/AIAnalysis`：`AIAnalysisViewModel`（来源/周期重算、生成与阻塞原因）、`AnalysisReportProviders`（`AnalysisReportProviding`、`LocalFoundationModelProvider` 结构化输出、`OpenAICompatibleProvider`）、分析页（统计卡片、趋势、Swift Charts 图表与环境摘要、AI 综合分析与报告）。
  - `Posture/Features/Siri`：`PostureIntents`（开始/结束监测、`QueryPostureStatsIntent`、`QueryLatestMeasurementIntent`、`SummarizeWorkplaceIntent`、`OpenEnvironmentMeasureIntent`、提醒设置系列 Intent、兼容 `QueryPostureStatusIntent`、`PostureShortcuts` 9 项 App Shortcuts；7 个查询/设置/综合摘要类 Intent 通过 iOS 27.3 可用性受限的 `ToolIntent` 暴露为 Siri AI Tool）、`SiriIntentServices`（`PostureIntentService`、`ReminderSettingsService`、AppEnum 扩展）；Siri 查询模型与格式化在 `Posture/Domain/IntentQueryModels.swift`，共享容器 `Posture/Core/Persistence/PostureStore.swift`。
- 数据流：摄像头帧 → Vision 关键点 → `PostureAnalyzer` → `PostureSnapshot` → `SharedDefaults`/`AppSettings` → AI 分析 / Siri 查询。摄像头画面只在本机内存中流转，不落盘、不上传。

## 分阶段计划

| 阶段 | 目标 | 验收 |
| --- | --- | --- |
| Phase 0（已提交基线） | 环境检查、PoseMon 与 Apple 文档调研、基线文档、工程与 Git、四项技术验证骨架 | 模拟器构建/测试/冒烟通过；**真机四项（摄像头+Vision、ARKit、Foundation Models、Siri AI Tool）标记为待验证，不阻塞后续阶段** |
| Phase 1 姿态监测 MVP（模拟器优先） | 输入源抽象与演示数据源、个人校准、姿态分类、持续时间状态机、TTS 语音提醒、监测会话与 SwiftData 持久化、真实图片/视频算法验证 | 模拟器测试全通过、演示流程可完整体验、真实图片/合成视频分类正确；真机补充验收后置 |
| Phase 2 环境测量（模拟器优先） | 5 类手动测量项目（地面基准/桌面高度/座椅高度/显示器相对桌面高度/坐姿到显示器水平距离）、ARKit 与模拟空间数据源共享计算与会话逻辑、SwiftData 测量记录与历史、侧面拍摄引导、监测时长统计 | 模拟器单元/流程/UI 测试全通过（测量→保存→历史→重测）；真实 ARKit 追踪与精度待真机验证 |
| Phase 3 智能反馈（模拟器优先） | 今日/近七日确定性统计与 Swift Charts、环境摘要（最新值与数值趋势）、结构化上下文、本地 Foundation Models 结构化报告、OpenAI 兼容云端接口（Keychain 配置）、四种提醒文案风格 | 模拟器统计/云端/Keychain/VM 单测与 UI 测试通过；真实端侧生成与真实云端服务调用待真机/用户配置验证 |
| Phase 4 Siri 深度集成 | 开始/结束监测页面衔接、今日/昨日/近七日姿态统计查询、按项目查询环境测量、提醒间隔/文案风格/语音开关修改、打开 AR 测量、综合摘要查询（组合查询 Intent，非 App Skill）、App Shortcuts 扩展、提醒间隔节流实际生效 | 模拟器服务层/参数/隔离/设置/节流测试与 UI 回归通过；最终收尾已补齐 iOS 27.3 `ToolIntent` 暴露与编译验证，真机 Siri 联调未验证 |
| Phase 5A 产品体验优化（方向 A） | 监测页紧凑状态条/底部控制区/折叠诊断/保存反馈、校准状态一致、演示标识单一、颈部前倾峰值改头前倾比（可选字段兼容旧记录）、监测与测量历史精简、测量项目两行自适应、分析页紧凑模型菜单与提示收敛、TabBar 底部安全区与按钮对比度；不新增功能与四 Tab 结构 | 模拟器 63 单元测试/15 suites + 2 UI tests 全通过；输出 45 张浅色/深色/390·402·440pt 截图；真机摄像头/AR/Siri/端侧模型仍为待验收项 |
| Phase 5B 场景回放与模拟器产品验收（真机暂缓） | 两段真实连续动作坐姿场景 + macOS Vision 仅关键点/时间戳预处理 + iOS 同步视频/骨架回放并复用正式校准/分类/状态机/语音/记录；真实办公照片 + 照片锚点模拟测点保留完整测量交互；保留合成骨架 `.demo` 作为自动化测试数据源；来源标注与模拟统计隔离；不开发场景编辑器 | 模拟器 68 单元测试/16 suites + 2 既有 UI tests 通过；模拟器实际走查截图与内置场景人工体验；等待用户亲自体验反馈后再决定真机联调 |
| Phase 5B.1 办公素材检查与同场景校准隔离 | 用生产 Vision 管线实测 Pexels #9883925/#5271737：背侧/髋部低置信或未入镜，正式分类全程/坐姿段 `insufficientData`、无法同场景校准；如实说明未新增办公场景、不改默认与阈值/模型/UI；新增回放校准上下文隔离（切场景/输入源清除，不跨人物/机位复用） | 69 单元测试/16 suites + 2 UI tests 通过；素材检查报告与 Vision 标注图归档；Xcode 27.3 DeviceHub 模拟器窗口置前运行当前应用等待体验反馈 |
| Phase 5B.2 办公场景部分人体可见性适配 | 解除头颈指标对髋部/躯干长度的依赖，髋部缺失时以肩宽通用比例 1.35 估算尺度；头颈/躯干可用性分开判断、独立累计局部校准；仅局部正常时显示“未评估”，仅全部指标不可计算才整体数据不足；保留完整人体公式/阈值/时间去抖；更新视角与校准引导；重验两段 Pexels，将 #5271737 接入默认办公场景 `office_desk` | 单元测试 82 tests/16 suites（80 通过、2 项 Vision 测试在模拟器跳过）+ 2 既有 UI tests 通过；办公场景局部监测/校准/未评估截图与两段素材实际 Vision 验证输出归档；DeviceHub 前台运行默认办公场景等待人工体验 |
| 最终收尾（Phase 5B.2 后） | 修复校准结束瞬间短暂显示“未检测到人体”；核实 Xcode 27.3 / SDK 27.3 并为 7 个查询/设置/综合摘要 Intent 增加 iOS 27.3 可用性受限的 `ToolIntent` 暴露；核对云端模型配置入口；整理最终 README、课程要求对应、运行指南、素材声明与验证结果 | 单元测试 84 tests/17 suites（82 通过、2 项 Vision 测试在模拟器跳过）+ 2 既有 UI tests 通过；真实云端报告生成因未提供有效配置未执行；相机权限操作、App Skill 不可用与真机待验证项如实记录 |
| 独立审查缺陷修复（最终冻结） | 修复 M1 摄像头无人帧/检测异常、M2 AI 报告异步竞态、M3 校准连续性与暂停计时/异常收尾、M4 PoseMon Apache-2.0 完整许可、M5 会话保存真实结果反馈；处理 S1–S8（恢复语音与强制收尾区分、确认异常次数文案、快照来源标记、统一 3–5 条建议校验、Keychain 优先 SecItemUpdate、统一头点几何检查、文档路径）；不新增功能、不提高最低部署版本、保留 10 Intent/9 App Shortcuts/7 ToolIntent | 单元测试 99 tests/18 suites（97 通过、2 项 Vision 在模拟器跳过、0 失败）+ 2 UI tests 通过；macOS Vision 验证脚本通过；OpenSpec 4 specs 严格校验通过；真实云端与真机项保持待验证声明 |

## 关键决策（Phase 0）

- D1 姿态识别：用 Vision `DetectHumanBodyPoseRequest`（17 关键点）替代 PoseMon 的 MoveNet TFLite，零模型资产、原生、本地。
- D2 复用边界：只复用 PoseMon 的设计思路（连续帧去抖、疑似/确认两段阈值、提醒防重复、预置语音），不复制 Apache-2.0 代码、`.tflite` 模型和音频资产。
- D3 相机方向：输出连接统一 `videoRotationAngle = 90`，Vision 用 `.up`；前置预览镜像而缓冲不镜像，骨架叠加按镜像映射并做 aspect-fill 对齐。
- D4 AR 测距：RealityKit `ARView` + `ARWorldTrackingConfiguration`（水平+垂直平面）+ `raycast(allowing: .estimatedPlane, alignment: .any)`，两次点击求三维欧氏距离。
- D5 端侧 AI：Foundation Models，`SystemLanguageModel.default.availability` 先判可用性，不可用时明示原因且不影响其他页面。
- D6 Siri：标准 `AppIntent` + `AppShortcutsProvider` 打底；iOS 27.3 起查询/设置/综合摘要类 Intent 通过 `ToolIntent` 暴露为 Siri AI Tool。最终收尾核实实际环境为 Xcode 27.3 / SDK 27.3、模拟器运行时 iOS 27.0；为保持最低部署版本 iOS 27.0，使用 `@available(iOS 27.3, *) extension ...: ToolIntent {}`（与 `@AppIntent(.tool)` 宏的一致性展开等价），当前 SDK 无公开 App Skill 注册 API，不宣称 App Skill。
- D7 跨进程数据：Phase 0 用 `UserDefaults.standard` 简化；后续如拆 App Intents Extension，再迁移到 App Group。
- D8 Prompt 与数据最小化：AI 分析只发送本机汇总文本（姿态状态、角度、测距），不发送画面。

## Phase 1 补充决策

- D9 输入与分析分离：`PoseFrameSource`（摄像头/演示/视频）统一产出 `PoseFrame`（`PoseJointName` + 归一化坐标 + 置信度 + 画面宽高比）；`PostureClassifier`、`CalibrationCollector`、`PostureStateMachine` 为纯逻辑，可在测试中直接驱动。
- D10 时间驱动去抖：`suspectDuration = 3s`、`confirmDuration = 6s`、`recoveryDuration = 1.5s`；确认只发一次事件，恢复稳定后发一次恢复事件；类别切换先收尾旧片段。
- D11 阈值标定：躯干倾斜未校准 20°、校准后相对基准 +12°；头前倾比未校准 0.18、校准后 +0.08（依据真实样本：标准图 trunk≈11.06°、head≈0.108；前倾图 trunk≈18.09°、head≈0.216）。
- D12 持久化：`MonitoringSessionRecord`（1）— `PostureEpisodeRecord`（多）级联关系；仅已确认异常片段入库；会话结束时未恢复片段以结束时间收尾。
- D13 验证分层：模拟器单元测试（纯逻辑 + SwiftData 内存）+ 模拟器 UI 测试/截图 + macOS 宿主脚本（真实图片/测试视频走生产 Vision 适配与分类器，因 iOS 模拟器无人体姿态计算设备）+ 真机待验证。
- D14 测量领域层：`MeasureItem`（5 项）、`MeasurementCalculator`（`.vertical` 取 Y 差值绝对值、`.horizontal` 取 X/Z 平面距离、`.none` 基准点无数值）、`MeasurementSessionState`（选择/点选/重测/取消/完成后再点自动重启）；ARKit 与模拟数据源共享同一套逻辑，用户手动选项目、不做家具目标检测。
- D15 模拟空间数据源：`SimulatedSpace` 预置 5 个三维测点（地面 0 / 桌面 0.74m / 椅面 0.45m / 显示器 1.05m / 坐姿位置 1.10m）；Phase 5B 起 `SimulatedSpaceView` 使用真实办公环境照片 + `photoAnchor` 归一化照片锚点，标识“真实办公照片 + 模拟测点 · 非真实 AR 测量”，历史来源“照片模拟空间（模拟测点）”。
- D16 测量记录持久化：`MeasurementRecord`（项目、数值米、来源、三维起终点、时间）；保存后同步 `latestMeasurementMeters` 供 Siri/AI 使用；历史页 `@Query` 倒序展示。
- D17 监测时长统计：`MonitoringSessionRecord` 新增 `standardSeconds/suspectSeconds/confirmedSeconds/noPersonSeconds`，按相邻帧时间戳差值累计实际秒数，历史展示时长；同时为摄像头模式增加侧面拍摄引导。
- D18 确定性统计与来源分离：`RecordOrigin` 将摄像头/AR 归为真实记录，场景回放/合成骨架（`.demo`）/照片模拟空间归为模拟记录，分别统计并明确标识；`PostureStatistics` 按今日/近七日与自然日分桶计算有效监测时长（标准+疑似+确认，不含无人）、参考姿态占比、异常时长、确认异常次数（状态机已确认异常次数，不等同于实际语音播报次数）及较昨日/前七日趋势；`EnvironmentSummarizer` 只按数值比较测量变化，不比较世界坐标。
- D19 结构化上下文与报告：`AnalysisReportContext`（JSON，仅统计与测量数值，不含画面/关键点/坐标）+ `AnalysisReportContent`（总体总结/习惯分析/建议）；模拟上下文强制携带演示数据声明，报告卡片标注来源。
- D20 模型接口：`AnalysisReportProviding` 抽象；本地 `LocalFoundationModelProvider` 使用 Foundation Models `@Generable` 结构化输出；云端 `OpenAICompatibleProvider` 调用 OpenAI 兼容 `/chat/completions`（`response_format: json_object`），兼容代码块包裹的 JSON 并分类错误。
- D21 云端配置安全：API Key 仅保存在本机 Keychain；模型来源默认本地，Base URL 与模型名称默认空，需用户显式选择云端并配置后才发起请求；请求只含结构化统计与测量数值。
- D22 提醒文案风格：`ReminderStyle`（温柔/严厉/幽默/简洁）持久化并在监测语音提醒与恢复提示中生效，设置页提供分段选择与文案示例。
- D23 共享存储与页面衔接：`PostureStore.shared` 供 App 与 App Intents 共用同一 SwiftData 容器；`AppRouter.monitorCommand` 以带 UUID 的一次性指令通知监测页执行现有 `start/stop`；打开环境测量选中 `.measure`，复用默认 AR/模拟空间模式；启动遇到 `.stop` 指令时跳过一次性的自动开始。
- D24 提醒间隔生效：`VoiceReminderGate` 让“提醒间隔”成为两次确认异常语音提醒的最小间隔（1–120 分钟），间隔内抑制播报；恢复提示仅针对实际播报过提醒的异常片段；`PoseMonitorViewModel.handleEvent(_:now:)` 统一处理事件与文案风格。
- D25 Siri 查询与来源隔离：`PostureStatsQueryPeriod`（今日/昨日/近七日）复用确定性统计（昨日以昨日为基准日计算并对比前日）；查询默认真实记录，显式模拟记录并明确标注；测量查询复用环境摘要；`SummarizeWorkplaceIntent` 组合姿态与环境数据，作为查询/综合摘要类 Siri AI Tool（非 App Skill）；`SiriSummaryFormatter` 集中输出文案。
- D26 最终收尾 SDK 27.3 核对与工具接入：实际 `xcodebuild -version` 为 Xcode 27.3（27C47），iPhoneOS / iPhoneSimulator SDK 均为 27.3，模拟器运行时为 iOS 27.0；SDK 存在 `ToolIntent` 与 `AppIntentTraits.tool`，但 `@AppIntent(.tool)` 仅可用于 iOS 27.3+ 类型。为兼顾 iOS 27.0 模拟器与 App Shortcuts，采用 `@available(iOS 27.3, *) extension ...: ToolIntent {}` 为 `QueryPostureStatsIntent`、`QueryPostureStatusIntent`、`QueryLatestMeasurementIntent`、`SummarizeWorkplaceIntent`、`SetReminderIntervalIntent`、`SetReminderStyleIntent`、`SetVoiceReminderIntent` 暴露工具一致性；开始/结束监测与打开测量仍为普通 App Intent。Xcode 编译、测试目标与 App Intents 元数据提取通过；SDK 中未发现公开 App Skill 注册 API，不将组合查询 Intent 宣称为 App Skill；真机 Siri 调用未执行。
- D27 Phase 5A 体验优化：监测页采用“顶部紧凑状态条 + 折叠诊断 + 底部控制区”，演示标识只保留一处，演示骨架整体下移不改变摄像头叠加；`AbnormalEpisodeInfo` / `PostureEpisodeRecord` 新增可选 `peakHeadForwardRatio`，颈部前倾峰值显示头前倾比、旧记录缺失显示“峰值 无数据”；测量项目 3+2 两行自适应，主列表不展示世界坐标、详情页保留；分析页用紧凑菜单切换本地/云端模型并合并重复提示，环境摘要单记录显示“首次记录”，分析页 ScrollView 与设置页 Form 预留悬浮 TabBar 底部空间，主/次/禁用按钮统一对比度。

- D28 Phase 5B 场景回放与模拟验收：`Scripts/preprocess_replay_scene` 在 macOS 复用生产 Vision `VideoPoseProcessor` 生成仅含真实时间戳与关键点的 JSON（过滤肩/髋/头点置信度不达标帧、约 10 fps），**不包含任何分类/状态标签**；iOS 端 `ReplayPoseFrameSource` 以 AVPlayer 静音循环视频 + 30Hz 时间观察者按媒体时间发射关键点，`PoseOverlayView` 新增 fit 映射与 `ReplayVideoView` 的 resizeAspect 对齐；`ReplaySceneCatalog` 内置“长椅看手机”（Mixkit #4899，默认，标准为主）与“瘫坐后仰”（Mixkit #49537，可确认躯干倾斜）两个场景；模拟器默认场景回放、真机默认摄像头，原 `.demo` 更名“合成骨架”保留为可重复自动化数据源；新增 `PoseSourceKind.sceneReplay` 映射 `.simulated`，历史橙色标注“场景回放（演示视频）”；照片模拟空间使用 PoseMon `standard_012.jpg`（Apache 2.0）+ 照片锚点；本阶段以人工体验验收为准，等待用户反馈后再决定真机联调。
- D29 Phase 5B.1 素材结论与校准隔离：Pexels #9883925（背侧固定机位，仅入场 0.733–1.800s 的 33 帧有指标，坐姿段 1633 帧 `insufficientData`）与 #5271737（正面近景，髋部 0/290 帧达 0.3，全程 `insufficientData`、校准 0 帧）均不满足正式分析前提，不加入场景、不改阈值或伪造关键点；通过 `SharedDefaults.calibrationContextID` 将校准绑定 `scene:<id>`/`demo`/`camera`，在 `start`/切换场景/切换输入源时清除不匹配校准（同场景保留），落实不跨人物/机位复用；Xcode 27.3 模拟器前台窗口为 `DeviceHub.app`。
- D30 Phase 5B.2 局部可见性适配：`PostureMetrics` 增加 `evaluationScope`（`headOnly`/`trunkOnly`/`full`）；躯干仍需肩+髋，头颈仅需肩+可靠头点（双耳中点→单耳→鼻）且头点在肩上方；髋部不可见时用 `fallbackTorsoToShoulderWidthRatio = 1.35`（来自现有完整人体场景躯干/肩宽中位数 1.31–1.40 的通用比例）估算躯干尺度，完整人体保持原 `torsoLength` 公式与阈值；`CalibrationCollector` 独立累计头颈/躯干样本，任一指标满 20 帧完成并只为采满指标写入中位数基准；状态机新增 `.partialNormal(PostureEvaluationScope)`（显示“头颈姿态良好 · 躯干未评估”等），保留 3s/6s/1.5s 去抖；诊断/设置不可计算指标显示“未评估”，只有两项均不可计算才整体 `insufficientData`；更新侧面/斜侧面/正面视角与校准引导；预处理保留肩+（头或髋）可评估帧，Pexels #5271737 接入默认场景 `office_desk`（97 帧/11.64s），#9883925 记录背侧验证边界不加入推荐场景。
- D31 最终收尾：`PoseMonitorViewModel.handle` 在校准完成当帧用新基准立即分类并进入正常/局部正常状态，避免下一帧前短暂显示“未检测到人体”；校准取消/失败回到“检测中”，不修改分类器与状态机核心规则。模拟器相机权限处理经过记录于内部开发记录 `docs/final/开发记录-模拟器相机权限.md`，最终交付说明仅保留当前验证范围；未卸载 App、未清理容器或删除记录；真实云端报告生成因未提供有效 API 配置而跳过，未索取或上传密钥。
- D32 独立审查缺陷修复（最终冻结）：M1 `PoseDetectionService.detectCameraFrame` 正常无人返回带时间戳空关键点帧、检测异常抛出并由 `CameraPoseFrameSource.onDetectionError` 反馈；`MonitoringSessionRecorder` 按无人帧与暂停/恢复计时，正确排除无人及校准时长。M2 `AIAnalysisViewModel` 以不可变上下文、来源、周期与 `activeGenerationID` 绑定每次请求，来源/周期/模型/记录变化使旧请求失效，过期结果/错误不覆盖当前状态。M3 `CalibrationCollector` 头颈/躯干独立维护连续样本，缺失仅重置对应指标；ViewModel 开始校准调用状态机 `endActiveEpisode` 收尾已确认片段并暂停记录器、完成/取消/失败恢复重建基准；状态机新增 `.episodeEnded` 区分强制收尾与真正 `.recovered`，仅真正恢复播报恢复语音。M4 随附两份 Apache-2.0 完整许可证文本；M5 `MonitoringSessionRecorder.finish` 返回 `MonitoringSessionSaveOutcome`，界面仅在成功时显示已保存，失败显示 `saveErrorMessage`。S2 文案统一“确认异常次数”；S3 `PostureSnapshot` 新增可选 `sourceRawValue`、最近测距新增来源存储，旧记录来源未知不推定真实；S5 本地/云端共用 `AnalysisReportContent.normalized/isValid`（3–5 条有效建议）；S6 `KeychainStore.save` 优先 `SecItemUpdate` 并在不存在时创建；S7 完整/局部共用 `isValidHeadGeometry`；S8 修正交付说明源码路径。
- D33 最终品牌与课程交付：iOS 用户可见显示名改为 `CFBundleDisplayName = PosE`（`project.yml` 与 `Posture/Info.plist` 同步，重新生成工程后保持一致）；正式产品名称统一为 PosE — Posture & Position Evaluation，用户可见 Siri 示例与 IntentDescription 更新为 PosE，App Shortcuts 仍使用动态 `applicationName` 占位符。内部工程名 `Posture`、`Posture.xcodeproj`、`Posture` Scheme、Target、`PRODUCT_NAME`、Swift 模块、Bundle Identifier `com.metahumanz.Posture`、签名配置、iOS 27.0 最低部署版本、SwiftData Schema/存储路径、UserDefaults Key、Keychain Service/Account、场景与校准标识、业务算法与页面布局全部保持不变。App Icon 使用本轮原创 CoreGraphics 1024×1024 无 alpha 图标（脚本 `Scripts/make_app_icon.swift`）接入 `AppIcon.appiconset`。本轮不新增功能或业务需求规格，OpenSpec 严格校验通过。

## 验证分层（Phase 1 起）

1. **模拟器自动化测试（99 tests / 18 suites，97 通过、2 项 Vision 测试在模拟器自动跳过、0 失败；另有 2 项 UI 测试通过，2026-12-20 最终审查修复回归）**：`PostureTests` 单元测试覆盖既有分类/局部校准/状态机/回放/照片空间/测量/SwiftData/统计/云端 provider/Keychain/Siri Intent/提醒节流，以及本轮 M1–M5 与 S1–S8 回归：摄像头无人帧与检测异常不伪装、前倾-离开-重入镜有效时长、延迟 provider 竞态（来源/周期/模型/记录变化不覆盖新状态）、校准连续样本 19+1+1 不足 20、某指标缺失只重置自身与头颈独立校准、校准暂停计时/异常片段只收尾一次、保存成功/失败注入、强制收尾不播报恢复语音、快照来源与旧记录未知、统一 3–5 条有效建议、完整人体头点几何检查。UI 测试覆盖照片模拟空间测量流程与分析页/设置页。
2. **实际算法测试（macOS 宿主，非模拟器）**：`Scripts/verify_pose_pipeline.sh` 在 macOS 宿主编译并运行生产 Vision 适配层、分类器与状态机，处理真实图片 `standard_012.jpg`/`forwardhead_010.jpg` 与测试视频 `posture_demo.mp4`（由真实图片合成，非真人录制），本轮修复后实测通过且分类/校准结果保持正确；`Scripts/preprocess_replay_scene.sh` 对真实连续动作视频跑生产 Vision 预处理生成场景关键点 JSON；Phase 5B.2 用同一生产管线重验 Pexels #5271737（290/290 帧仅头颈、可校准无异常）与 #9883925（坐姿段 1632 帧仅头颈、背侧视角不加入推荐场景）。
3. **模拟器 UI 测试与人工验收**：`PostureUITests` 覆盖照片模拟空间完整测量流程及分析页来源/周期切换与设置页文案风格并附截图；监测页由用户完成 Phase 5B.2 人工抽查（场景回放、局部头颈监测/校准/未评估、长椅、瘫坐后仰异常提醒、历史来源、合成骨架），最终收尾修复校准结束瞬间“未检测到人体”显示；模拟器无真实摄像头/真实 AR 追踪/端侧 Foundation Models。
4. **真机验证（尚未进行）**：真机摄像头 + Vision 实时识别、ARKit 空间追踪与测量精度、Foundation Models 端侧结构化输出、真实云端报告生成（未提供有效 API 配置，跳过）、iOS 27.3 真机 Siri AI Tool 自然语言调用（编译与 ToolIntent 一致性已接入，Siri 运行时未验证）、App Skill 注册（SDK 无公开 API，未做且不宣称）。

## PoseMon 调研结论（Apache 2.0）

- 检测：MoveNet Thunder（TFLite，单姿态 17 关键点）；分类：51 维输入（17×3：x/y/score）的 MLP（128→64→3 softmax），类别 `standard`/`crossleg`/`forwardhead`，训练集约 876 张。
- 连续判断：`poseRegister` 记录上一帧类别，仅同类连续帧累加计数；>30 帧进入疑似（suspect），>60 帧确认并播放提醒；缺失目标 >30 帧显示无目标；每类提醒播放后置标志位，防止重复播放，状态切换后重置。
- 语音：使用预置音频（`R.raw.*`），不依赖在线 TTS。

## 参考

- PoseMon：https://github.com/linyiLYi/pose-monitor （Apache License 2.0，Copyright (c) Lin Yi，源自 TensorFlow Examples；`standard_012.jpg` 用作照片模拟空间背景；完整许可证随附于 `PostureTests/Fixtures/PoseMon-LICENSE-Apache-2.0.txt` 与 `Posture/Resources/Scenes/PoseMon-LICENSE-Apache-2.0.txt`，适用范围见 NOTICE/CREDITS）
- Mixkit Stock Video Free License：https://mixkit.co/license/ （场景回放素材 #4899、#49537，详见 `Posture/Resources/Scenes/CREDITS.txt`）
- Pexels License：https://www.pexels.com/license/ （场景回放素材 #5271737，详见 `Posture/Resources/Scenes/CREDITS.txt`）
- Apple：`DetectHumanBodyPoseRequest`、`ARWorldTrackingConfiguration`、`FoundationModels`、`AppIntents` / `ToolIntent` / App Shortcuts 文档。
