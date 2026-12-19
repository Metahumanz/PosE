# Design

## Context

Phase 5B.1 的 `PostureClassifier.metrics` 只在 `shoulders + hips` 同时存在时计算躯干角和头前倾比；`CalibrationCollector.add` 要求两项指标同时存在，`isComplete` 还以躯干样本数为准。因此 #5271737（髋部 0/290 帧 ≥0.3）全程无法生成指标，#9883925 坐姿段 1633 帧为 `insufficientData`。本轮要求在不改核心阈值/时间去抖、不伪造数据的前提下，支持办公场景上半身/髋部遮挡时的局部头颈监测与校准。

## Decisions

### 1. 头颈指标独立计算与尺度

- 躯干指标保持原条件：左右肩 + 左右髋中点均高置信，公式 `atan2(dx, dy)` 不变。
- 完整人体可见（左右肩 + 左右髋均可用）时头颈仍用原公式 `headOffset / torsoLength`，保证现有完整人体识别与阈值行为不变。
- 髋部不可用（缺失或任一髋置信 <0.3）时：
  - 要求左右肩、可靠头点（`headPoint` 优先级：双耳中点 → 左耳 → 右耳 → 鼻）均可用；
  - 肩宽（按 `imageAspect` 校正）必须产生大于 0.02 的估算躯干长度；
  - 头点纵坐标需高于肩中点（`head.y > shoulders.y`），避免不适用几何/倒置头点被当成头前倾；
  - 估算躯干长度 = 肩宽 × `fallbackTorsoToShoulderWidthRatio`（默认 1.35）。该比例来自现有完整人体场景 `bench_phone`（中位数 1.399）与 `slouch_recline`（1.309）的躯干/肩宽分布，是通用人体比例，不针对 Pexels 视频调参；阈值仍沿用未校准 0.18 / 校准增量 0.08。
- 可用性由 `PostureMetrics.evaluationScope` 推导：两项均有 → `.full`；仅头颈 → `.headOnly`；仅躯干 → `.trunkOnly`；均无 → `nil`（整体数据不足）。

### 2. 局部校准

- `add` 只要有任一指标即接受并分别追加样本；两项均无则拒绝计数。
- `progress.collectedFrames = min(max(trunkSamples.count, headSamples.count), requiredFrames)`。
- `isComplete` 任一指标样本数 ≥ requiredFrames。
- `makeCalibration` 只为样本数 ≥ requiredFrames 的指标计算中位数：髋部遮挡场景生成 `baselineHeadForwardRatio` 非空、`baselineTrunkLeanDegrees` 为空的校准；完整人体同时写入两项，保持原中位数算法与 `sampleCount` 语义。
- `PostureCalibration.calibrationScope` 根据两个可选基准推导已校准范围，用于监测页与设置页显示“仅头颈/仅躯干”，不新增持久化字段。

### 3. 局部状态与时间去抖

- `PostureMonitorState` 新增 `.partialNormal(PostureEvaluationScope)`：
  - `.headOnly` → “头颈姿态良好 · 躯干未评估”
  - `.trunkOnly` → “躯干姿态良好 · 头颈未评估”
  - 完整人体仍为 `.normal`（“姿态良好”）。
- 状态机在异常候选点的去抖等待期（<3s）对局部指标返回对应 `.partialNormal`，不显示为全身“姿态良好”；进入 3s 疑似、6s 确认、1.5s 恢复逻辑与峰值记录保持不变；已确认异常恢复后回到对应正常/局部正常状态；当前异常依赖的指标消失时按原数据不足语义收尾并触发恢复事件。
- 只有分类为 `.insufficientData`（两项指标均不可计算）才进入“检测中”；`.noPerson` 行为不变。`.partialNormal` 在会话记录中计入标准时长/帧数，不计入异常；不修改 SwiftData 模型。

### 4. 界面与引导

- 诊断区有有效帧但指标不可计算显示“未评估”，无有效帧/未运行时仍显示“—”。
- 状态条在局部或无指标可用时显示“未评估：躯干/头颈/头颈、躯干”提示（局部正常标题已含“未评估”时不重复）。
- 侧面/斜侧面/正面引导：侧面可评估头颈前倾与躯干倾斜（髋部需入镜）；斜侧面可评估头颈前倾，髋部入镜时兼顾躯干；正面以躯干倾斜为主，头颈前倾建议用侧面或斜侧面。校准引导改为头肩入镜校准头颈、髋部入镜同时校准躯干。
- 设置页已校准状态下，缺失基准显示“未评估”，不再以 0 显示。

### 5. 场景与素材验证

- 预处理过滤条件改为 `hasShoulders && (hasHead || hasHips)`，仍保持真实帧时间戳与约 10fps 采样，只输出时间戳与关键点。
- Pexels #5271737 实测 290/290 帧 `headOnly`、未校准与校准后均 `standard/headOnly`、全程无事件；起始 20 帧完成仅头颈校准（baselineHead=0.132）。将其原样复制为 `office_desk.mp4` 并生成 `office_desk.pose.json`（97 帧），加入目录并设为模拟器默认场景。
- Pexels #9883925 实测更新后坐姿段 1632 帧 `headOnly`、不再整体数据不足；但背侧视角无法可靠判断前后前倾，且无持续姿态变化，故仅记录验证结果/边界（入场期误校准会产生误报，说明需稳定坐姿参考），不加入推荐场景。
- 保留 Phase 5B.1 校准上下文隔离规则：不同场景/输入源切换清除校准；`office_desk` 默认场景上下文为 `scene:office_desk`。

## Trade-offs

- 肩宽估算尺度是为无髋场景提供的通用近似，不等同于真实躯干长度；因此局部评估在界面始终明确标注另一维度“未评估”，并通过场景内校准进一步适配个人比例。
- 2D 关键点无法可靠自动区分正面/背面；本轮通过更新拍摄引导说明视角适用范围，背面素材不纳入推荐场景，未引入额外人脸/朝向模型。
- 部分正常状态与会话标准时长合并统计，避免改动 SwiftData 结构；界面与诊断区仍显式区分未评估维度。

## Verification

- 新增/更新单测覆盖：髋部遮挡与低置信、仅头颈正常/前倾、仅单耳、头点几何不适用、头/肩低置信、全部指标不可用、仅头颈校准与混合累计、局部正常未评估状态、局部异常时间去抖与恢复、快照 Codable、局部正常记录时长、办公场景正式管线与默认上下文。
- 全量单元/UI 测试回归；两段 Pexels 生产 Vision 验证输出与标注图归档 `docs/phase-5b.2/`；模拟器 DeviceHub 前台运行最新构建并截图。
