# Posture 项目基线

原生 iOS 个人坐姿及工作环境管理应用（工程代号 Posture，正式名称待定）。目标是在 iPhone 真机上用 Apple 原生框架完成「实时坐姿监测 + AR 工作环境测量 + 智能反馈 + Siri AI 集成」。

## 产品范围

| 能力域 | 说明 | 对应 Spec |
| --- | --- | --- |
| 姿态监测 | 前置摄像头实时人体关键点、个人校准、异常姿态判定、语音提醒 | `openspec/specs/posture-monitoring/spec.md` |
| 环境测量 | ARKit 空间追踪、表面取点、两点三维距离测量 | `openspec/specs/environment-measurement/spec.md` |
| 智能反馈 | 本地监测记录、提醒设置、Foundation Models 端侧分析、可替换云端接口 | `openspec/specs/feedback-insights/spec.md` |
| Siri 集成 | App Intents / App Shortcuts、iOS 27.3 Siri AI Tools（`@AppIntent(.tool)`） | `openspec/specs/siri-integration/spec.md` |

约束：本地优先，摄像头画面默认不上传云端；只用 Apple 原生框架，不引入第三方依赖；不过度设计，按 Phase 增量交付。

## 技术架构

- 语言与工程：Swift 6（Swift 6 language mode）、SwiftUI、Swift Observation（UI 侧 `@MainActor @Observable`）、SwiftData（Phase 2 引入）、XcodeGen 管理工程文件。
- 模块划分（代码目录对应）：
  - `Posture/App`：App 入口（注入 SwiftData 容器）、4 个 Tab 的根视图（监测 / 测量 / 分析 / 设置）。
  - `Posture/Domain`：与 UI/摄像头无关的纯逻辑——`PoseFrame`、`PostureClassifier`（分类/指标/阈值/校准结构）、`CalibrationCollector`、`PostureStateMachine`、`DemoPoseFactory`。
  - `Posture/Core`：`AppRouter`、`AppSettings`（UserDefaults 持久化 + Observation）、`SharedDefaults`（与 App Intent 共享的轻量数据）、`PostureModels`、`SpeechReminder`（AVSpeechSynthesizer）、`Persistence/`（SwiftData 会话与异常片段模型 + 记录器）。
  - `Posture/Features/PostureMonitor`：输入源 `PoseFrameSource`（`CameraPoseFrameSource`、`DemoPoseFrameSource`）、`PoseDetectionService`（Vision 适配层）、`VideoPoseProcessor`（录制视频离线逐帧）、`PoseMonitorViewModel`、`PostureMonitorScreen`、历史记录页、预览与骨架叠加视图。
  - `Posture/Features/EnvironmentMeasure`：`EnvironmentMeasureViewModel`（模式/项目/会话/保存）、`ARMeasureContainer`（RealityKit `ARView` + ARKit raycast，受控点位渲染）、`SimulatedSpaceView`（模拟空间示意场景与可点选模拟测点）、`EnvironmentMeasureScreen`、`MeasurementHistoryView`；领域逻辑在 `Posture/Domain/MeasurementModels.swift`，持久化在 `Posture/Core/Persistence/MeasurementRecord.swift`。
  - `Posture/Features/AIAnalysis`：`PostureAIModel`（Foundation Models `SystemLanguageModel` / `LanguageModelSession`）、分析页。
  - `Posture/Features/Siri`：`StartMonitoringIntent`、`QueryPostureStatusIntent`、`SetReminderIntervalIntent`、`PostureShortcuts: AppShortcutsProvider`。
- 数据流：摄像头帧 → Vision 关键点 → `PostureAnalyzer` → `PostureSnapshot` → `SharedDefaults`/`AppSettings` → AI 分析 / Siri 查询。摄像头画面只在本机内存中流转，不落盘、不上传。

## 分阶段计划

| 阶段 | 目标 | 验收 |
| --- | --- | --- |
| Phase 0（已提交基线） | 环境检查、PoseMon 与 Apple 文档调研、基线文档、工程与 Git、四项技术验证骨架 | 模拟器构建/测试/冒烟通过；**真机四项（摄像头+Vision、ARKit、Foundation Models、Siri AI Tool）标记为待验证，不阻塞后续阶段** |
| Phase 1 姿态监测 MVP（模拟器优先） | 输入源抽象与演示数据源、个人校准、姿态分类、持续时间状态机、TTS 语音提醒、监测会话与 SwiftData 持久化、真实图片/视频算法验证 | 模拟器测试全通过、演示流程可完整体验、真实图片/合成视频分类正确；真机补充验收后置 |
| Phase 2 环境测量（模拟器优先） | 5 类手动测量项目（地面基准/桌面高度/座椅高度/显示器相对桌面高度/坐姿到显示器水平距离）、ARKit 与模拟空间数据源共享计算与会话逻辑、SwiftData 测量记录与历史、侧面拍摄引导、监测时长统计 | 模拟器单元/流程/UI 测试全通过（测量→保存→历史→重测）；真实 ARKit 追踪与精度待真机验证 |
| Phase 3 智能反馈 | 历史仪表盘与统计、个性化提醒设置、端侧模型生成报告、可替换云端模型接口 | 无网络可用端侧闭环；云端需显式开启 |
| Phase 4 Siri 深化 | 查询历史报告、按对象查询测量结果、修改更多设置、Siri AI Skills/Tools 全量元数据 | 真机 Siri 自然语言调用通过 |

## 关键决策（Phase 0）

- D1 姿态识别：用 Vision `DetectHumanBodyPoseRequest`（17 关键点）替代 PoseMon 的 MoveNet TFLite，零模型资产、原生、本地。
- D2 复用边界：只复用 PoseMon 的设计思路（连续帧去抖、疑似/确认两段阈值、提醒防重复、预置语音），不复制 Apache-2.0 代码、`.tflite` 模型和音频资产。
- D3 相机方向：输出连接统一 `videoRotationAngle = 90`，Vision 用 `.up`；前置预览镜像而缓冲不镜像，骨架叠加按镜像映射并做 aspect-fill 对齐。
- D4 AR 测距：RealityKit `ARView` + `ARWorldTrackingConfiguration`（水平+垂直平面）+ `raycast(allowing: .estimatedPlane, alignment: .any)`，两次点击求三维欧氏距离。
- D5 端侧 AI：Foundation Models，`SystemLanguageModel.default.availability` 先判可用性，不可用时明示原因且不影响其他页面。
- D6 Siri：标准 `AppIntent` + `AppShortcutsProvider` 打底；iOS 27.3 起为核心 Intent 增加 `@AppIntent(.tool)` 暴露为 Siri AI Tool（需 Xcode 27.3 / SDK 27.3 编译）。
- D7 跨进程数据：Phase 0 用 `UserDefaults.standard` 简化；后续如拆 App Intents Extension，再迁移到 App Group。
- D8 Prompt 与数据最小化：AI 分析只发送本机汇总文本（姿态状态、角度、测距），不发送画面。

## Phase 1 补充决策

- D9 输入与分析分离：`PoseFrameSource`（摄像头/演示/视频）统一产出 `PoseFrame`（`PoseJointName` + 归一化坐标 + 置信度 + 画面宽高比）；`PostureClassifier`、`CalibrationCollector`、`PostureStateMachine` 为纯逻辑，可在测试中直接驱动。
- D10 时间驱动去抖：`suspectDuration = 3s`、`confirmDuration = 6s`、`recoveryDuration = 1.5s`；确认只发一次事件，恢复稳定后发一次恢复事件；类别切换先收尾旧片段。
- D11 阈值标定：躯干倾斜未校准 20°、校准后相对基准 +12°；头前倾比未校准 0.18、校准后 +0.08（依据真实样本：标准图 trunk≈11.06°、head≈0.108；前倾图 trunk≈18.09°、head≈0.216）。
- D12 持久化：`MonitoringSessionRecord`（1）— `PostureEpisodeRecord`（多）级联关系；仅已确认异常片段入库；会话结束时未恢复片段以结束时间收尾。
- D13 验证分层：模拟器单元测试（纯逻辑 + SwiftData 内存）+ 模拟器 UI 测试/截图 + macOS 宿主脚本（真实图片/测试视频走生产 Vision 适配与分类器，因 iOS 模拟器无人体姿态计算设备）+ 真机待验证。
- D14 测量领域层：`MeasureItem`（5 项）、`MeasurementCalculator`（`.vertical` 取 Y 差值绝对值、`.horizontal` 取 X/Z 平面距离、`.none` 基准点无数值）、`MeasurementSessionState`（选择/点选/重测/取消/完成后再点自动重启）；ARKit 与模拟数据源共享同一套逻辑，用户手动选项目、不做家具目标检测。
- D15 模拟空间数据源：`SimulatedSpace` 预置 5 个三维测点（地面 0 / 桌面 0.74m / 椅面 0.45m / 显示器 1.05m / 坐姿位置 1.10m），`SimulatedSpaceView` 示意场景点选；模拟器默认该模式并明确标识“模拟点，非真实 AR 测量”。
- D16 测量记录持久化：`MeasurementRecord`（项目、数值米、来源、三维起终点、时间）；保存后同步 `latestMeasurementMeters` 供 Siri/AI 使用；历史页 `@Query` 倒序展示。
- D17 监测时长统计：`MonitoringSessionRecord` 新增 `standardSeconds/suspectSeconds/confirmedSeconds/noPersonSeconds`，按相邻帧时间戳差值累计实际秒数，历史展示时长；同时为摄像头模式增加侧面拍摄引导。

## 验证分层（Phase 1 起）

1. **模拟测试**：`sh PostureTests` 单元测试（分类、校准、状态机、演示序列、SwiftData 内存持久化）。
2. **实际算法测试**：`Scripts/verify_pose_pipeline.sh` 在 macOS 宿主编译并运行生产源码，处理真实图片 `standard_012.jpg`/`forwardhead_010.jpg` 与测试视频 `posture_demo.mp4`（由真实图片合成，非真人录制；`VideoPoseProcessor` 支持任意录制视频）。
3. **模拟器 UI 测试与冒烟**：`PostureUITests`（模拟器完整测量流程：选择项目→点选模拟测点→结果→保存→历史→重测→再保存，附截图）；监测演示数据源自跑截图确认“姿态良好 → 颈部前倾（确认异常）”。
4. **真机验证（待验证）**：摄像头 + Vision、ARKit 空间追踪与测量精度、Foundation Models、iOS 27.3 Siri AI Tool。

## PoseMon 调研结论（Apache 2.0）

- 检测：MoveNet Thunder（TFLite，单姿态 17 关键点）；分类：51 维输入（17×3：x/y/score）的 MLP（128→64→3 softmax），类别 `standard`/`crossleg`/`forwardhead`，训练集约 876 张。
- 连续判断：`poseRegister` 记录上一帧类别，仅同类连续帧累加计数；>30 帧进入疑似（suspect），>60 帧确认并播放提醒；缺失目标 >30 帧显示无目标；每类提醒播放后置标志位，防止重复播放，状态切换后重置。
- 语音：使用预置音频（`R.raw.*`），不依赖在线 TTS。

## 参考

- PoseMon：https://github.com/linyiLYi/pose-monitor （Apache License 2.0，Copyright (c) Lin Yi，源自 TensorFlow Examples）
- Apple：`DetectHumanBodyPoseRequest`、`ARWorldTrackingConfiguration`、`FoundationModels`、`AppIntents` / `ToolIntent` / App Shortcuts 文档。
