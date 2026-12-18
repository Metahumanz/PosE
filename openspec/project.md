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
  - `Posture/App`：App 入口、4 个 Tab 的根视图（监测 / 测量 / 分析 / 设置）。
  - `Posture/Core`：`AppRouter`、`AppSettings`（UserDefaults 持久化 + Observation）、`SharedDefaults`（与 App Intent 共享的轻量数据）、`PostureModels`。
  - `Posture/Features/PostureMonitor`：`CameraService`（AVCaptureSession + 竖屏输出）、`PoseDetectionService`（Vision `DetectHumanBodyPoseRequest`）、`PostureAnalyzer`（Phase 0 启发式角度判定）、`PoseMonitorViewModel`、预览与骨架叠加视图。
  - `Posture/Features/EnvironmentMeasure`：`ARMeasureContainer`（RealityKit `ARView` + ARKit `ARWorldTrackingConfiguration` + raycast）、测量页。
  - `Posture/Features/AIAnalysis`：`PostureAIModel`（Foundation Models `SystemLanguageModel` / `LanguageModelSession`）、分析页。
  - `Posture/Features/Siri`：`StartMonitoringIntent`、`QueryPostureStatusIntent`、`SetReminderIntervalIntent`、`PostureShortcuts: AppShortcutsProvider`。
- 数据流：摄像头帧 → Vision 关键点 → `PostureAnalyzer` → `PostureSnapshot` → `SharedDefaults`/`AppSettings` → AI 分析 / Siri 查询。摄像头画面只在本机内存中流转，不落盘、不上传。

## 分阶段计划

| 阶段 | 目标 | 验收 |
| --- | --- | --- |
| Phase 0（本轮） | 环境检查、PoseMon 与 Apple 文档调研、基线文档、工程与 Git、四项技术验证 | 模拟器构建通过 + 单元测试通过；真机完成摄像头/Vision、ARKit 测距、Foundation Models、Siri AI Tool 四项验证 |
| Phase 1 姿态监测 MVP | 个人姿态校准、去抖状态机、连续异常判定、TTS 语音提醒、监测记录模型（SwiftData） | 真机长时间监测误报可控、提醒不重复 |
| Phase 2 环境测量完善 | 测量对象分类（桌面/座椅/显示器）、“地面基准 + 高度差”测量、记录与历史视图 | 记录可持久化并在历史统计中呈现 |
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

## PoseMon 调研结论（Apache 2.0）

- 检测：MoveNet Thunder（TFLite，单姿态 17 关键点）；分类：51 维输入（17×3：x/y/score）的 MLP（128→64→3 softmax），类别 `standard`/`crossleg`/`forwardhead`，训练集约 876 张。
- 连续判断：`poseRegister` 记录上一帧类别，仅同类连续帧累加计数；>30 帧进入疑似（suspect），>60 帧确认并播放提醒；缺失目标 >30 帧显示无目标；每类提醒播放后置标志位，防止重复播放，状态切换后重置。
- 语音：使用预置音频（`R.raw.*`），不依赖在线 TTS。

## 参考

- PoseMon：https://github.com/linyiLYi/pose-monitor （Apache License 2.0，Copyright (c) Lin Yi，源自 TensorFlow Examples）
- Apple：`DetectHumanBodyPoseRequest`、`ARWorldTrackingConfiguration`、`FoundationModels`、`AppIntents` / `ToolIntent` / App Shortcuts 文档。
