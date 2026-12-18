# Tasks

## 1. 输入与领域解耦
- [x] 1.1 新增 `PoseFrame` / `PoseJointName` / `DetectedJoint` 领域模型
- [x] 1.2 新增 `PoseFrameSource` 协议与 `CameraPoseFrameSource`
- [x] 1.3 新增 `DemoPoseFactory` + `DemoPoseFrameSource`（10 fps，确定性模拟关键点）
- [x] 1.4 新增 `VideoPoseProcessor`（`AVAssetReader.outputProvider(for:)` 异步逐帧 + Vision）
- [x] 1.5 `PoseDetectionService` 改为 Vision 适配层（新 `DetectHumanBodyPoseRequest`，输出 PoseFrame）

## 2. 领域逻辑
- [x] 2.1 `PostureClassifier`：躯干角 + 头前倾比、校准相对阈值/未校准绝对阈值
- [x] 2.2 `CalibrationCollector`：20 帧有效样本，中位数基准，可取消/重置
- [x] 2.3 `PostureStateMachine`：3s 疑似 / 6s 确认 / 1.5s 恢复；类别切换、无人、数据不足处理
- [x] 2.4 `PostureCalibration` 持久化到 `SharedDefaults`，`AppSettings` 管理状态

## 3. 会话、语音与持久化
- [x] 3.1 SwiftData 模型：`MonitoringSessionRecord`、`PostureEpisodeRecord`
- [x] 3.2 `MonitoringSessionRecorder`：帧计数、异常片段创建/收尾、会话结束
- [x] 3.3 `AppSettings` / `PostureApp` 接入 `.modelContainer`
- [x] 3.4 `SpeechReminderPlayer`（AVSpeechSynthesizer）+ 文案 + 开关设置
- [x] 3.5 重写 `PoseMonitorViewModel`：输入源切换、校准、状态机、事件、持久化、快照

## 4. 界面
- [x] 4.1 监测页：演示/摄像头切换、演示场景、校准进度、状态面板、校准徽标、记录入口
- [x] 4.2 监测记录页：会话列表、异常片段（类别/时长/峰值角）、空状态
- [x] 4.3 设置页：语音提醒开关、校准状态与清除校准

## 5. 测试与验证
- [x] 5.1 单元测试：`PostureClassifier`、`CalibrationCollector`、`PostureStateMachine`、`DemoPoseFactory`
- [x] 5.2 SwiftData 内存持久化测试：`MonitoringSessionRecorder`
- [x] 5.3 真实图片/测试视频夹具 + macOS 宿主验证脚本（2 张真实图片、40 帧视频、校准后场景）
- [x] 5.4 模拟器测试全通过（Vision 推理依赖项在模拟器跳过，真机启用）
- [x] 5.5 模拟器演示流程冒烟截图：姿态良好 → 颈部前倾（确认异常）
- [ ] 5.6 真机验证：摄像头 + Vision、ARKit、Foundation Models、Siri AI Tool（待验证，不阻塞）
