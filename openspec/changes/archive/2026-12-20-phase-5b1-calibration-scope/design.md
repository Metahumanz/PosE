# Design

## Context

Phase 5B 的回放校准沿用全局 `AppSettings.calibration`，允许在“长椅看手机”（公园长椅人物、正面远景）校准后直接切换到“瘫坐后仰”（棚拍西装人物、横屏机位）并沿用基准。Phase 5B.1 明确“使用同一场景内的参考姿态进行校准，不跨人物或机位复用校准结果”。同时本轮需要评估两段 Pexels 办公素材能否作为新的办公场景。

## Material Review Results

- 工具：生产 `VideoPoseProcessor`（Vision `DetectHumanBodyPoseRequest`）、`PostureClassifier`（`minJointConfidence = 0.3`）、`CalibrationCollector`（20 帧且同时需要 trunk 与 head）、`PostureStateMachine`；不修改阈值。
- Pexels #9883925：3840×2160 / 30 fps / 55.615s / 1668 帧（Vision 1666）。固定背侧机位，前约 1.8s 入场落座，其后背向办公。肩/耳/鼻持续高置信，但左髋仅 3.1% 帧 ≥0.3，右髋 80%；trunk+head 指标同时可用仅 33 帧（0.733–1.800s 入场窗口）；坐姿段 1633 帧 `insufficientData`，状态机全程仅 33 帧“姿态良好”+1633 帧“检测中”，无确认异常/恢复事件。不能作为稳定参考或姿态变化验证。
- Pexels #5271737：1920×1080 / 25 fps / 11.64s / 291 帧（Vision 290）。正面 3/4 中近景，髋部及以下完全在画外；左、右髋 0/290 帧 ≥0.3（均值 0.15/0.17，最大 0.21），肩/耳/鼻 100% 连续。trunk 0 帧、head 0 帧；分类 290/290 `insufficientData`；状态机全程“检测中”；校准接受 0/拒绝 290；可见肩中点位移范围仅 x 0.029 / y 0.056，主要为打字细微动作。无法校准或产生正式姿态结果。
- 结论：不将任一素材加入场景列表/设为默认；不拼接素材、不改阈值或伪造结果。

## Calibration Context Isolation

- 上下文标识函数：`PoseMonitorViewModel.calibrationContextID(for:replaySceneID:)`：场景回放为 `scene:<sceneID>`，合成骨架 `demo`，摄像头 `camera`。
- 持久化上下文：`SharedDefaults.calibrationContextID`（UserDefaults 键 `posture.calibrationContextID`）；与既有 `posture.calibration` 配套；不新增/修改 SwiftData 模型。
- 规则：进入 `start()`、`setInput`、`setReplayScene` 时调用 `prepareCalibrationForCurrentContext()`：若 `settings.calibration` 已校准且其上下文与当前不一致，调用 `settings.clearCalibration()` 回到未校准默认阈值；随后将上下文标记为当前值。完成校准时写入当前上下文标识。
- 效果：
  - 在长椅场景校准后停留在/重新进入长椅场景（同人物同机位），校准保留；
  - 切换到瘫坐后仰、合成骨架或摄像头时校准被清除，不跨人物/机位/输入源复用；用户需在当前场景内重新校准；
  - 旧版本遗留的未标记校准（上下文为空）在进入上下文时会被视为不匹配而清除，避免误复用来源不明的校准。

## Trade-offs

- 不在场景间保留各自的多套历史校准（清除而非分场景持久化）；这保证最严格的跨人物/机位隔离，但用户切回旧场景需重新校准。若未来需要多场景各自持久化校准，可再扩展键结构。
- 因素材不满足关键点可见性要求，本轮无新办公场景可用；已在前台打开 DeviceHub（Xcode 27.3 的模拟器窗口）保持现有默认场景运行并说明阻塞，等待用户提供合规素材后再集成。

## Verification

- 单元测试 69 tests / 16 suites：替换跨场景复用测试为同场景校准 + 跨场景/输入源清除与同场景保留测试；其余全量回归。
- 既有 UI 测试全量回归。
- 模拟器前台 DeviceHub 展示运行中的当前应用；保存素材检查标注图与原始 Vision 输出。
