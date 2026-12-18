# Proposal

## Why

Phase 0 仅验证了技术可行性；真机验证后置后，需要用模拟器优先的方式尽快把姿态监测做成可完整体验、可自动化验证的正式业务模块。核心风险在于输入与分析耦合、异常判断依赖逐帧噪声、以及缺少可持久化的会话记录。

## What Changes

- 分离输入与分析：
  - 新增 `PoseFrameSource` 抽象；`CameraPoseFrameSource`、`DemoPoseFrameSource`、`VideoPoseProcessor` 统一产出 `PoseFrame`（与 Vision 解耦的关键点帧）。
  - 领域层纯逻辑：`PostureClassifier`（基于校准基准的躯干倾斜与颈部前倾判定）、`CalibrationCollector`（中位数个人基准）、`PostureStateMachine`（持续时间去抖）。
- 实现个人校准：采集 20 帧有效样本（中位数），保存到 UserDefaults，支持重新校准与清除；未校准使用默认绝对阈值并提示。
- 实现监测会话与 SwiftData 持久化：`MonitoringSessionRecord`、`PostureEpisodeRecord`、`MonitoringSessionRecorder`；监测记录页展示会话与已确认异常片段。
- 实现语音提醒：确认异常时用 `AVSpeechSynthesizer` 播报一次，恢复后一次正向反馈，可在设置中关闭。
- 模拟器演示数据源：明确标注“演示数据源 · 模拟关键点”，10 fps 驱动，支持自动循环/固定场景，完整走通校准、状态机、语音、持久化、历史。
- 真实图片与测试视频算法验证：新增测试夹具（2 张真实坐姿图片、1 段由真实图片合成的测试视频）、macOS 宿主验证脚本（复用生产代码）、iOS 单元测试在模拟器跳过 Vision 推理并在真机启用。
- 设置页新增语音提醒开关、校准状态与清除校准。

## Capabilities

### New Capabilities

- `posture-monitoring`: 新增“监测会话与本地记录”“演示数据源”需求，扩展校准/去抖/语音提醒细节。
- `feedback-insights`: 个性化提醒设置补充语音提醒开关。

### Modified Capabilities

- `posture-monitoring`
- `feedback-insights`

## Impact

- 代码：`Posture/Domain/`、`Posture/Features/PostureMonitor/`、`Posture/Core/Persistence/`、`Posture/Core/SpeechReminder.swift`、`Posture/Features/PostureMonitor/PostureMonitorScreen.swift`、`Posture/Features/Settings/SettingsScreen.swift`。
- 测试：`PostureTests/` 6 个测试套件、`PostureTests/Fixtures/`、`Scripts/verify_pose_pipeline.sh`。
- 依赖：新增 SwiftData、AVFoundation（TTS）、QuartzCore；无第三方依赖。
- 真机验证项（摄像头+Vision、ARKit 测距、Foundation Models、Siri AI Tool）继续标记为待验证，不阻塞开发。
