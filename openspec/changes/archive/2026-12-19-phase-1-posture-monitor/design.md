# Design

## Context

Phase 0 的监测页把 AVCaptureSession、Vision 调用和简单角度判定耦合在 ViewModel 中，只能真机验证。Phase 1 改为「输入源 → 领域逻辑 → 会话记录/提醒」三层，UI 只消费状态，模拟器用演示数据源跑完整业务。

## Goals / Non-Goals

**Goals:**
- 输入与算法解耦，核心逻辑可脱离摄像头/UI 独立测试。
- 模拟器端到端体验：演示数据源 → 校准 → 疑似/确认 → 语音 → 历史记录。
- 真实图片/测试视频走同一套 Vision 适配 + 分类器完成算法验证。
- 不引入第三方依赖，保持轻量。

**Non-Goals:**
- 不实现 AR 模拟空间数据（Phase 2）。
- 不实现历史统计图表、提醒调度（Phase 3）。
- 不实现 Siri AI Tool（受 SDK 27.3 限制，Phase 4）。

## Decisions

### 输入层
- `PoseFrame`：时间戳（相对数据源起点秒）、`[DetectedJoint]`（`PoseJointName` + 归一化坐标 + 置信度）、画面宽高比、来源 `PoseSourceKind`。
- `PoseFrameSource` 协议（@MainActor）：`start()/stop()` + `onFrame` 回调。
  - `CameraPoseFrameSource`：AVCaptureSession（竖屏 rotation 90）→ `PoseDetectionService`（新 Vision `DetectHumanBodyPoseRequest`）→ PoseFrame。
  - `DemoPoseFrameSource`：10 fps 定时器 + `DemoPoseFactory`（确定性骨架 + 自动时间表）。
  - `VideoPoseProcessor`：`AVAssetReader.outputProvider(for:)` 异步逐帧 + Vision，返回 `[PoseFrame]`。

### 领域逻辑
- 指标：躯干角 = 肩中点—髋中点连线相对竖直方向夹角（按画面宽高比校正）；头前倾比 = 头部（双耳中点，缺省单耳/鼻）相对肩中点的水平像素偏移 / 躯干像素长度。
- 分类（`PostureClassifier`）：分别计算躯干/头部相对基准的超出比例分数，取最大者；未校准用绝对阈值（躯干 20°、头前倾比 0.18），已校准用增量阈值（躯干 +12°、头前倾比 +0.08）。阈值为真实图片样本标定：标准样本 trunk≈11.06°、head≈0.108；前倾样本 trunk≈18.09°、head≈0.216。
- 校准（`CalibrationCollector`）：要求同时有躯干与头前倾指标，采集 20 帧取中位数；未校准 `sampleCount == 0`。
- 状态机（`PostureStateMachine`）：时间驱动（非帧数），`suspectDuration = 3s`、`confirmDuration = 6s`、`recoveryDuration = 1.5s`；确认时仅发一次 `.confirmed(episode)`，恢复稳定后发一次 `.recovered(episode)`；未确认异常被正常帧或数据不足直接取消；异常类别切换先收尾旧片段。

### 会话与持久化
- `MonitoringSessionRecord`（开始/结束时间、来源、各状态帧数、确认片段数、级联异常片段）与 `PostureEpisodeRecord`（类别、开始/确认/结束时间、峰值躯干角）。
- `MonitoringSessionRecorder` 负责帧计数与片段生命周期；页面隐藏/切换输入源/点击结束时 `finish()` 收尾。
- 历史记录页用 `@Query` 实时展示会话与异常片段。

### 语音
- `SpeechReminderPlaying` 协议 + `AVSpeechSynthesizer` 实现（zh-CN）；播报文案由 `PosturePhrases` 提供，便于测试与替换。设置项 `voiceReminderEnabled` 持久化在 UserDefaults。

### 验证策略
- **模拟器单元测试**：分类器、校准、状态机、演示序列、SwiftData 内存持久化。
- **实际算法测试（macOS 宿主）**：`Scripts/verify_pose_pipeline.sh` 编译生产源码，对真实图片 `standard_012.jpg`/`forwardhead_010.jpg` 与合成测试视频 `posture_demo.mp4` 运行 Vision + 分类器，并验证“以标准图校准后前倾图被判为 forwardHead”。
- **模拟器 UI 冒烟**：安装启动应用，默认演示数据源自动运行，截图确认“姿态良好 → 颈部前倾（确认异常）”状态流转与演示标识。
- **真机验证**：摄像头+Vision、ARKit 测距、Foundation Models、Siri AI Tool 仍待验证。

## Risks / Trade-offs

- iOS 27 模拟器缺少 Vision 人体姿态计算设备（新/旧请求均报无可用计算设备），因此 iOS 测试中两项 Vision 测试通过 `.enabled(if: !simulator)` 跳过，由 macOS 宿主脚本覆盖实际算法；真机仍需复验。
- 前置/正面视角对“颈部前倾”不敏感（头在双肩之间水平偏移≈0），更依赖侧面视角或校准；界面提示保持上半身完整入镜，后续可增加侧面引导。
- 测试视频由两张真实图片经 ffmpeg 合成，非真人录制；`VideoPoseProcessor` 已支持任意录制视频，真机/后续可替换为真实录制素材。
- 异常帧持久化仅在“确认”后创建，短暂的疑似片段不入库，避免噪声。
- Phase 0 的 `UserDefaults` 中的旧格式 `PostureSnapshot` 解析失败时静默视为无记录，可接受。
