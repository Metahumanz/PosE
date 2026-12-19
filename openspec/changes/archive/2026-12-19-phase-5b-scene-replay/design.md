# Design

## Context

Phase 5B 的目标是让用户在模拟器中评估接近真实产品的体验，而非继续扩充虚拟骨架或预设点示意。用户明确要求：暂缓真机联调；使用真实连续动作视频 + macOS Vision 预处理关键点序列，在 iOS 模拟器中与视频同步回放并复用正式校准、姿态分类、状态机、语音提醒及记录逻辑；不得预设分类结果；AR 场景使用真实工作环境照片 + 模拟测点并保留完整交互；保留原合成骨架作为可重复自动化测试数据源；场景回放与模拟空间记录明确标注来源、不混入真实使用统计；优先复用已有代码，只提供少量代表性内置场景，不做场景编辑器；完成后启动模拟器保持应用运行供用户亲自体验并等待反馈。

## Goals / Non-Goals

**Goals:**
- 真实连续动作视频与真实关键点在 iOS 模拟器中逐帧对齐、循环播放。
- 分析链路 100% 复用正式实现，JSON 不含任何分类/状态标签。
- 真实办公照片上的模拟测点保留原有图标/标识/交互/数值/历史。
- 合成骨架模式保留且可重复，用于自动化测试与演示。
- 来源明确且统计隔离；由人工体验作为最终验收。

**Non-Goals:**
- 不进入真机联调，不验证真机摄像头/ARKit/Foundation Models/Siri。
- 不开发场景编辑器、不提供上传/录制自定义场景功能。
- 不改变姿态分类阈值、状态机去抖时长、校准算法、语音提醒节流与 SwiftData 记录模型。
- 不将模拟记录纳入真实使用统计或报告。

## Decisions

### 1. 预处理与数据格式（macOS 宿主）
- `Scripts/preprocess_replay_scene.swift` 编译并复用生产 `PoseFrame.swift`、`PoseDetection.swift`、`VideoPoseProcessor.swift`，通过 Vision `DetectHumanBodyPoseRequest` 对真实视频逐帧检测。
- 仅保留肩（左右）、髋（左右）与头点（双耳/单耳/鼻）置信度 ≥ 0.3 的帧，并按约 10 fps（帧间隔 ≥ 0.085s）采样；保留原始归一化坐标、置信度与真实帧时间戳，不修改关键点。过滤低置信/缺关键点帧是为了避免 `insufficientData` 穿插导致正式状态机反复清零异常片段（已在真实素材上验证，否则无法确认异常）。
- JSON 结构：`id/title/subtitle/videoFile/duration/imageAspect/sampleFPS/processingNote/frames[]`；每帧仅 `timestamp` 与 `joints[{name,x,y,confidence}]`，明确不包含 `classification`/`postureClass`/`postureLabel` 等字段（单元测试断言字段集合）。
- 内置素材（详见 `Posture/Resources/Scenes/CREDITS.txt` 与 `docs/phase-5b/`）：
  - `bench_phone`（长椅看手机）：Mixkit #4899，12.6s 竖屏 9:16 720×1280，101 帧；未校准/校准均保持标准为主，不触发确认异常，用于体验实时姿态良好与校准。
  - `slouch_recline`（瘫坐后仰）：Mixkit #49537 3.5–14.5s，11s 横屏 1280×720，76 帧；未校准约 7.2s 确认躯干倾斜并触发语音提醒；在长椅场景校准后仍能确认躯干倾斜（单元测试覆盖）。

### 2. iOS 同步回放与渲染
- `ReplayPoseFrameSource: PoseFrameSource`：
  - `kind = .sceneReplay`，持有静音 `AVPlayer`、已解码关键点帧与 `ReplaySceneTimeline`。
  - `start()` 回到起点后添加 30Hz 周期时间观察者并播放；`tick(mediaTime:)` 在媒体时间越过关键点帧时间戳时发射 `PoseFrame`，帧 `timestamp` 使用 `CACurrentMediaTime() - startTime` 保证跨循环单调递增，供状态机/记录器使用。
  - 循环：媒体时间到达结尾时暂停、发射空关键点帧清空骨架、异步 seek 到 0 后继续播放，避免上一轮骨架残留。
  - 关键点帧 `imageAspect`、坐标与视频资源匹配；`PoseFrame.source = .sceneReplay`。
- `ReplayVideoView`：`AVPlayerLayer` + `.resizeAspect` 全屏居中；`PoseOverlayView` 新增 `mapping: .fill / .fit`（默认 `.fill` 保持摄像头与合成骨架逻辑不变），回放使用 `.fit`，与视频层缩放/原点完全一致。
- 页面：回放模式背景为暗色渐变 + 视频层 + 顶部 `systemBackground` 渐隐遮罩（保证导航标题在视频上可读）；状态条只保留一处“场景回放 · 演示视频”徽标；底部控制区为三段输入源（场景回放/合成骨架/摄像头）、场景菜单、校准按钮、校准进度与回放说明；保留结束保存反馈、诊断折叠与错误提示。
- 场景切换时 `setReplayScene` 停止并从新场景重新开始会话（新会话记录），不复用旧骨架或状态机状态。

### 3. 复用正式分析链路
- `PoseMonitorViewModel.handle(frame)` 未改变核心逻辑：`PostureClassifier`（校准后相对阈值/未校准默认阈值）、`CalibrationCollector` 20 帧中位数、`PostureStateMachine`（3s 疑似、6s 确认、1.5s 恢复）、`VoiceReminderGate` + `SpeechReminderPlayer`、`MonitoringSessionRecorder` 全部复用。
- 回放校准同样采集 20 个有效帧并取中位数持久化；在“长椅看手机”校准后切“瘫坐后仰”仍能确认异常（测试覆盖），实际校准后监测截图确认“已校准 + 姿态良好”。
- 合成骨架 `.demo` 保留：`DemoPoseFrameSource` 与 `DemoPoseFactory` 不变，`.demo` rawValue 不变以保证旧记录兼容，仅界面名称改为“合成骨架”并以“合成骨架 · 模拟关键点”徽标标识；默认场景自动循环仍是自动化可重复数据源。

### 4. 来源标注与统计隔离
- `PoseSourceKind` 新增 `.sceneReplay`；`displayName`：`.camera 摄像头`、`.demo 合成骨架（模拟关键点）`、`.sceneReplay 场景回放（演示视频）`、`.video 录制视频`、`.image 真实图片`；新增 `isSimulated`。
- `RecordOrigin(poseSource:)`：`.camera → .real`，`.demo/.sceneReplay → .simulated`，`.video/.image → nil`；测量 `.ar → .real`、`.simulated → .simulated`。
- `MonitoringSessionRecord.statInput`/`MeasurementRecord.statInput` 继续按 `RecordOrigin` 过滤，场景回放与照片模拟空间记录进入“模拟记录”，真实报告/统计仅含摄像头与 AR。
- 监测历史来源文字用橙色强调模拟来源；分析页来源徽章、空状态、报告声明与 Siri 模拟来源副标题同步说明“场景回放 / 合成骨架 / 照片模拟空间”。

### 5. 照片模拟空间
- 真实照片 `office_photo.jpg`（来自 PoseMon `standard_012.jpg`，Apache 2.0）放入资产目录 `OfficeScenePhoto`。
- `SimulatedSpacePoint` 增加 `photoAnchor: CGPoint`（归一化原点左上）；保持 5 个三维位置不变，测量值（桌面 0.74m、椅面 0.45m、显示器 1.05m、坐姿 1.10m、坐姿到显示器 0.75m）与既有测试不变。
- `SimulatedSpaceView`：`GeometryReader` 中按照片宽高比 fit 计算照片区域；背景为模糊填充照片，前景为清晰照片；Canvas 按锚点绘制选中高亮与青色连线；按钮仍为 `space-point-<id>`，保持 76×48 可点击区与标签。
- 界面徽标每处仅一处“真实办公照片 + 模拟测点 · 非真实 AR 测量”；历史来源显示“照片模拟空间”/“照片模拟空间（模拟测点）”；模拟器默认仍为模拟空间，真机支持 ARKit 时默认 AR。

## Risks / Trade-offs

- 预处理过滤低置信帧会省略视频中短暂缺失关键点的片段（如瘫坐场景开头约 1.16s）；骨架在这些片段暂不显示，但不会伪造关键点或预设分类；窗口间隙最长约 0.56s。
- 横屏“瘫坐后仰”以 aspect-fit 居中显示，画面带约 226pt 高；不裁剪是因为裁剪会破坏 Vision 对髋部关键点检测（实测裁剪后全部丢失髋部置信度）。
- 回放循环时清空骨架并等待视频开头重新出现关键点，状态机会短暂进入无人；这是正式状态机对真实缺失帧的正常响应。
- 在“瘫坐后仰”场景上直接校准会把后仰基准当作标准姿态，属于正式校准语义；体验指南建议先在“长椅看手机”校准再切换场景。
- 真实视频与关键点同步依赖 AVPlayer 媒体时间 + 30Hz 观察者，存在至多约 1 帧（~33ms）+ 0.05s 提前量的视觉误差；不影响正式状态机时长判断。
- 未新增 UI 自动化覆盖监测页（持续刷新易触发 XCUITest idle 等待）；监测回放/校准/切换/历史/分析由实际模拟器体验与截图验证，用户人工验收为准。

## Migration / Verification

- 数据兼容：不新增 SwiftData 字段；`sourceRawValue` 新值 `sceneReplay` 旧版本忽略/按未知回退，不需要数据迁移。
- 验证：
  - `PostureTests`：68 tests / 16 suites，包括场景 JSON 解码与字段白名单、正式分类状态机事件（长椅无确认、瘫坐 7.2s 确认躯干倾斜）、长椅校准后瘫坐仍确认、来源映射（场景回放/合成骨架模拟、摄像头真实、视频图片排除）、照片锚点有效。
  - `PostureUITests`：既有 `MeasurementFlowUITests`（照片模拟空间测量→保存→历史→重测）与 `AnalysisScreenUITests` 全量通过。
  - 模拟器实际体验截图：默认长椅回放与骨架对齐、校准已校准/姿态良好、菜单切换瘫坐后仰确认异常、监测历史来源与片段、合成骨架切换、照片模拟空间测量/保存/历史、分析模拟来源统计。
  - 最终保持模拟器应用运行并等待用户亲自体验反馈；真机联调继续暂缓。
