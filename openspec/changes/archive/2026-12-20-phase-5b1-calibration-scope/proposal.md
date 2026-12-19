# Proposal

## Why

Phase 5B.1 要求检查用户提供的两段 Pexels 办公素材（#9883925、#5271737），选择适合的办公视频加入回放并设为模拟器默认场景；同时明确要求使用同一场景内的参考姿态校准，不跨人物或机位复用校准结果，不得为适配素材调整分类阈值或伪造结果。

## What Changes

- **素材检查结论**：两段 Pexels 素材经生产 `VideoPoseProcessor` + Vision + `PostureClassifier` + `PostureStateMachine` 实测均不适合：
  - #5271737：正面 3/4 中近景，髋部完全未入镜（髋关节置信度 0/290 帧达 ≥0.3），正式指标与分类 290/290 为 `insufficientData`，无法校准，可见动作幅度很小。
  - #9883925：背侧固定机位，坐姿阶段左右髋不能同时满足置信度阈值，仅入场 0.733–1.800s 的 33 帧有指标（非稳定坐姿参考），其余 1633 帧 `insufficientData`，无确认异常或姿态变化判定。
  - 因此不新增/替换办公场景，不改变模拟器默认场景（仍为 `长椅看手机`），未修改分类阈值、算法、状态机、数据模型或 UI。
- **同场景校准隔离（必要回放适配）**：
  - `SharedDefaults` 持久化 `calibrationContextID`（`scene:<sceneID>` / `demo` / `camera`）。
  - `PoseMonitorViewModel` 在启动、切换场景、切换输入源与校准完成时校验上下文；已有校准上下文不匹配时清除，回到未校准默认阈值；同一场景（同一人物/机位）保留其校准。
  - 更新 `ReplaySceneTests` 覆盖同场景校准生效与跨场景/输入源校准清除；更新 Phase 5B 体验文档与新增 Phase 5B.1 素材检查报告。

## Capabilities

- `posture-monitoring`：修改“场景回放与关键点同步”要求中的校准规则（仅同场景内有效，不跨人物/机位复用）及对应 scenario 描述。

## Impact

- 代码：`Posture/Core/SharedDefaults.swift`、`Posture/Features/PostureMonitor/PoseMonitorViewModel.swift`
- 测试：`PostureTests/ReplaySceneTests.swift`
- 文档：`docs/phase-5b.1/素材检查报告.md`、`docs/phase-5b/场景回放与模拟空间体验说明.md`、`README.md`、`openspec/project.md`
- 素材：未新增/修改应用内场景素材与 `CREDITS.txt`；Pexels 素材检查证据与标注图存入 `docs/phase-5b.1/`
