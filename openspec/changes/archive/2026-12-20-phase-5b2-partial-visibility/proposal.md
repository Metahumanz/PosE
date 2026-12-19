# Proposal

## Why

Phase 5B.1 实测两段真实办公素材（Pexels #5271737、#9883925）均因髋部遮挡/低置信而无法完成姿态分析：`PostureClassifier` 将头颈指标计算放在 `shoulders + hips` 分支内，`CalibrationCollector` 又要求每帧同时具备躯干与头颈指标，导致实际办公中常见的上半身/髋部遮挡场景完全不可用。需要在不针对特定视频调参、不伪造关键点或分类结果的前提下，解除不必要的关键点依赖，让局部可见场景也能支持可靠的局部评估。

## What Changes

- **头颈与躯干指标解耦**：躯干指标仍要求左右肩与左右髋；头颈指标仅要求左右肩与可靠头点（双耳中点 → 单耳 → 鼻），并在头点位于肩上方时可用；髋部不可见时以肩宽按通用人体比例估算躯干尺度（现有完整人体场景躯干/肩宽中位数约 1.31–1.40，取 1.35），完整人体可见时保持原 `torsoLength` 公式与阈值不变。
- **分开判断可用性**：`PostureMetrics` 暴露 `evaluationScope`（`headOnly`/`trunkOnly`/`full`）与未评估描述；分类仍返回 `.posture(...)`，只有全部有效指标均不可计算时才为 `.insufficientData`。
- **局部校准**：`CalibrationCollector` 独立累计头颈与躯干样本；任一指标采满 20 帧即完成，只为采满样本的指标写入中位数基准；髋部遮挡时仅头颈校准可用，并将已采基准范围持久化于既有 `PostureCalibration` 可选字段（不修改 SwiftData 模型）。
- **状态与界面**：新增 `PostureMonitorState.partialNormal(PostureEvaluationScope)`，显示“头颈姿态良好 · 躯干未评估”/“躯干姿态良好 · 头颈未评估”；保留 3s/6s/1.5s 时间去抖与异常片段/提醒；诊断区不可计算指标显示“未评估”，设置页未评估基准显示“未评估”；校准摘要显示“已校准 · 仅头颈/仅躯干”。
- **拍摄引导**：更新摄像头模式引导，明确侧面、斜侧面、正面视角分别可评估的姿态；校准引导说明头肩与髋部入镜范围。
- **办公场景接入**：预处理过滤改为“肩部 +（头部或髋部）”；用更新后的正式管线重验两段 Pexels 视频；将适配后的 #5271737 作为 `office_desk`（“办公桌笔记本”）内置场景并设为模拟器默认，保留 `bench_phone`、`slouch_recline` 与合成骨架；#9883925 记录验证与边界，不加入推荐场景。
- **测试与文档**：补充部分人体可见、髋部遮挡/低置信、头/肩低置信、仅局部指标可用、局部校准、局部正常未评估与时间去抖、场景回放等测试；更新 Phase 5B 文档、Phase 5B.2 报告与 `CREDITS.txt`。

## Capabilities

- `posture-monitoring`：修改实时关键点识别诊断、个人姿态校准、异常判定与去抖、侧面拍摄引导、场景回放与关键点同步要求，并新增“局部可见与头颈/躯干独立评估”要求。

## Impact

- 代码：`Posture/Domain/PostureClassifier.swift`、`Posture/Domain/CalibrationCollector.swift`、`Posture/Domain/PostureStateMachine.swift`、`Posture/Domain/ReplayScene.swift`、`Posture/Core/Persistence/MonitoringSessionRecorder.swift`、`Posture/Features/PostureMonitor/PoseMonitorViewModel.swift`、`Posture/Features/PostureMonitor/PostureMonitorScreen.swift`、`Posture/Features/Settings/SettingsScreen.swift`、`Scripts/preprocess_replay_scene.swift`
- 素材：`Posture/Resources/Scenes/office_desk.mp4`、`office_desk.pose.json`、`CREDITS.txt`
- 测试：`PostureTests/{PostureClassifierTests,CalibrationCollectorTests,PostureStateMachineTests,MonitoringSessionRecorderTests,ReplaySceneTests}.swift`
- 文档：`docs/phase-5b.2/验证报告.md` 与截图/实测输出、`docs/phase-5b/场景回放与模拟空间体验说明.md`、`README.md`、`openspec/project.md`
- 非目标：不修改 AR 测量、云端 AI、Siri/App Intents、SwiftData 模型结构、分类阈值常量与演示骨架数据源。
