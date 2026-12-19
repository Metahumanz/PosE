# Proposal

## Why

Phase 5A 完成后，模拟器仍依赖虚拟骨架与预设空间示意图。用户反馈仅凭合成关键点与示意场景不足以评估真实产品体验：真实视频中的连续动作、Vision 关键点与画面同步、正式校准/分类/状态机/语音/记录链路，以及真实办公照片上的测量交互都需要在模拟器中可亲手体验。真机联调暂缓，新增 Phase 5B 场景回放与模拟器产品验收。

## What Changes

- **坐姿场景回放**：
  - 内置两段真实连续动作视频场景（“长椅看手机”“瘫坐后仰”），在 macOS 宿主通过项目生产 `VideoPoseProcessor` / Vision `DetectHumanBodyPoseRequest` 预处理，生成仅包含真实时间戳与人体关键点的 JSON（不包含任何分类、状态或提醒标签）。
  - 预处理只保留肩、髋与头部关键点置信度达标的帧并按约 10 fps 采样；iOS 端不读取预设分类，完全复用正式 `PostureClassifier`、`CalibrationCollector`、`PostureStateMachine`、`VoiceReminderGate`、`MonitoringSessionRecorder` 实时分析。
  - 新增 `ReplayPoseFrameSource`：静音循环播放真实视频，按媒体时间戳同步发射关键点帧（会话时间戳单调递增）；新增 `ReplayVideoView` 与 `PoseOverlayView` fit 映射，视频与骨架逐帧对齐。
  - 模拟器默认进入“场景回放”，底部控制区提供场景菜单、校准、诊断与保存反馈；真机默认仍为摄像头。
- **AR 场景模拟（照片模拟空间）**：
  - 模拟空间改用真实办公环境照片（PoseMon `standard_012.jpg`，Apache 2.0）作为背景，5 个模拟三维测点通过照片归一化锚点定位。
  - 保留点选、连线、测量、保存、历史、重测/取消与全部既有数值；界面明确标注“真实办公照片 + 模拟测点 · 非真实 AR 测量”，历史来源标注“照片模拟空间”。
- **保留合成骨架模式**：
  - 原 `.demo` 数据源保留并更名为“合成骨架”，作为可重复的自动化测试/演示数据源，仍可在输入源分段控件切换，场景菜单与自动循环行为不变。
- **来源标注与统计隔离**：
  - 新增 `PoseSourceKind.sceneReplay`（显示“场景回放（演示视频）”）；`RecordOrigin` 将场景回放与合成骨架归为模拟记录，摄像头为真实记录，视频/图片不参与统计；照片模拟空间归为模拟记录。
  - 监测历史以橙色明确标注场景回放来源；分析页模拟/真实记录分开统计，空状态与报告声明同步更新。
- **验收与交付**：
  - 新增场景时间序列/正式管线/校准兼容/来源隔离/照片锚点单元测试；保留既有 UI 测试全量回归；归档 OpenSpec、更新 README/project.md 与 `docs/phase-5b/` 素材来源与体验指南；启动模拟器并保持应用运行供用户亲自体验反馈。
  - 本阶段以实际产品体验为验收依据，不以自动化测试数量代替人工验收；等待用户反馈后再决定是否进入真机联调。

## Capabilities

### New Capabilities

- 无新增独立能力域；场景回放与照片模拟空间分别并入既有 `posture-monitoring` 与 `environment-measurement`。

### Modified Capabilities

- `posture-monitoring`：新增“场景回放与关键点同步”要求；调整默认模拟器输入、演示数据源（合成骨架）定位、来源标注与记录隔离。
- `environment-measurement`：模拟空间改为真实办公照片 + 模拟测点并更新来源标识、历史标注与来源归属。
- `feedback-insights`：模拟记录范围扩展到场景回放/合成骨架/照片模拟空间，明确不混入真实统计与报告。

## Impact

- 代码/资源：
  - `Posture/Domain/{PoseFrame,ReplayScene,InsightsModels,MeasurementModels,AnalysisModels}.swift`
  - `Posture/Features/PostureMonitor/{ReplayPoseFrameSource,ReplayVideoView,PoseOverlayView,PoseMonitorViewModel,PostureMonitorScreen,MonitoringHistoryView}.swift`
  - `Posture/Features/EnvironmentMeasure/{SimulatedSpaceView,EnvironmentMeasureScreen}.swift`
  - `Posture/Features/AIAnalysis/AIAnalysisScreen.swift`、`Posture/Features/Siri/{PostureIntents,SiriIntentServices}.swift`、`Posture/Core/Persistence/InsightsRecordAdapters.swift`
  - `Posture/Resources/Scenes/`（两段视频、两份 `.pose.json`、`CREDITS.txt`）、`Posture/Resources/Assets.xcassets/OfficeScenePhoto.imageset/`
  - `Scripts/preprocess_replay_scene.{swift,sh}`
- 测试：`PostureTests/{ReplaySceneTests,MeasurementDomainTests,EnvironmentMeasureFlowTests}.swift`；既有 UI 测试全量回归。
- 数据：不新增 SwiftData 模型；`sourceRawValue` 新增 `sceneReplay` 取值，旧记录仍可解码。
- 不涉及：真机摄像头/ARKit/Siri/端侧模型联调、场景编辑器、复杂权限或云端上传范围变更。
