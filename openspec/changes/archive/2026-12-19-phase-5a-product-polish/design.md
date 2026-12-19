# Design

## Context

Phase 5A 走查确认当前界面功能完整，但监测页控制卡片挤压骨架主体、演示/提示重复、校准中状态不一致、悬浮 TabBar 遮挡底部、监测历史可读性弱、测量项目截断与分析页提示堆叠等问题降低产品感。用户已确认采用“方向 A：内容为主、控制与提示做减法”，并提出 7 项具体要求。

## Goals / Non-Goals

**Goals:**
- 以监测画面/骨架、测量场景、统计图表为视觉主体，控制与提示收敛。
- 修复 P0/P1 体验问题并覆盖必要 P2；保持原生 SwiftUI、iOS 27 Liquid Glass、系统语义色与四 Tab 结构。
- 颈部前倾峰值使用真实头前倾比，兼容旧记录并如实显示无数据。
- 不改变演示数据源与业务流程，保证无真机可完整演示。

**Non-Goals:**
- 不新增核心功能、不增加新 Tab 或功能入口。
- 不进行大规模架构重构，不改变云端上传内容与 Intent 行为。
- 不把详细模型配置迁出设置页，不做聊天式 AI 页面。

## Decisions

### 监测页信息架构
- ZStack 保持全屏 `PoseOverlayView`；仅将前景覆盖层拆为顶部紧凑状态条 + 底部控制区。
- 状态条第一行：状态点 + `statusTitle`（`isCalibrating` → “校准中”，`!isRunning` → “未开始监测”，否则状态机 displayName）+ 诊断展开按钮；第二行：校准图标/摘要 + 演示徽标（仅演示模式一处）。
- 诊断区 `LazyVGrid` 2×2 展示关键点、处理帧率、躯干角、头前倾比；默认折叠，无有效帧显示 `—`。
- 底部控制区整合输入源 segmented、演示场景 `Menu`、校准按钮、校准进度与摄像头侧面引导；移除旧 `sourceCard` / `calibrationCard` / `sideGuidanceCard` / `hintText` 重复结构。
- 演示数据源没有真实摄像头画面，`PoseOverlayView` 新增 `verticalOffset`（仅演示模式 130pt）下移骨架；摄像头模式保持 0，不改变画面与骨架对齐。
- 保存反馈：监测页 `stopMonitoring()` 在 `model.isRunning` 时调用 `stop()` 并显示顶部保存条（`.task(id:)` 5 秒自动隐藏，可点“查看记录”跳转历史）；`onDisappear` 仍直接 `stop()` 不显示提示。

### 峰值口径与 SwiftData 兼容
- `AbnormalEpisodeInfo` 新增 `peakHeadForwardRatio: Double?` 并提供显式初始化器默认 nil，既有调用点与事件模型保持兼容。
- `PostureStateMachine` 在片段进行中分别累计 `peakAngle`（躯干角）与 `peakHeadForwardRatio`（头前倾比），确认/恢复事件同时携带；`PostureEpisodeRecord` 新增可选 `peakHeadForwardRatio`，SwiftData 轻量迁移自动补 nil。
- 历史展示规则封装在 `PostureEpisodeRecord.peakSummaryText`：`.forwardHead` 仅使用 `peakHeadForwardRatio`（nil → “峰值 无数据”）；`.trunkLean` 使用 `peakAngleDegrees`（nil → “峰值 无数据”）。旧记录即使有 `peakAngleDegrees=0` 也不会误显示为颈部前倾峰值。

### 监测历史布局
- 移除 `totalFrames` 展示。
- 每个会话：标题/来源、总时长与确认异常次数、四列实际时长网格（标准/疑似/确认/无人·检测，caption2 + footnote 等宽数字）、可选未正常结束提示、异常片段行（类别、持续时间、峰值摘要）。

### 测量页与历史
- 项目选择改为 `VStack` 两行：前 3 项一行、后 2 项一行；按钮 `.frame(maxWidth: .infinity)`，标题 `lineLimit(2)` + `minimumScaleFactor(0.85)`，选中 accent 填充，未选中 `secondarySystemGroupedBackground` + 1pt 描边，确保浅深色均可见。
- `EnvironmentMeasureViewModel.addPoint` 在 `session.item == nil` 时设置 `errorMessage = "请先选择要测量的项目"` 并直接返回；`SimulatedSpaceView` 新增 `isDimmed` 弱化未选项目时的测点。
- 按钮：`MeasurePrimaryButtonStyle` 根据 `isEnabled` 切换语义色胶囊/可读次级文字；次要按钮 `.bordered` + `.tint(.primary)`。
- `MeasurementHistoryView` 主列表改为 `NavigationLink` + `MeasurementRecordRow`（项目、数值/基准点、来源 `shortDisplayName`、时间、`MeasureItem.pointPathLabel`），不显示坐标；`MeasurementRecordDetailView` 展示完整信息与“空间坐标（仅本次记录）”分区（起点/终点坐标 + 不参与跨会话比较说明）。

### 分析页与设置页
- 分析页保留 `analysis-origin-badge` 与两个 segmented Picker，但合并到同一行；统计卡/趋势 2×2/图表紧凑布局让首屏可见图表。
- 模型来源改为标题右侧 `Menu`，标识 `analysis-model-source`，菜单项为“本地模型/云端模型”并带当前项 checkmark；设置页保留分段选择与详细配置。
- AI 状态提示仅保留一条 `generateBlocker` 说明（空数据/本地不可用/云端未配置三选一），移除重复警告与 `modelSource.detail`；`AnalysisReportProviders` 在模拟器环境返回明确原因“模拟器不支持端侧 Foundation Models”。
- 图表 Y 轴单位移至标题行“单位：分钟”；X 轴使用 `InsightsFormatting.dayLabel` 输出 `12/13 … 今天`，避免七日历标签截断。
- 环境摘要在 `valueDeltaMeters == nil` 时：`history.count >= 2` → “无可比数据”，否则 → “首次记录”，不再展示“— / 较上次”。
- AI 生成按钮与测量保存按钮使用自定义 `ButtonStyle` 处理禁用态可读文字与底色，保持 Button 语义与既有 accessibility identifier。
- 分析页 ScrollView 末尾放置 72pt 透明占位；设置页 Form 末尾追加无背景 56pt Section，避免 iOS 27 悬浮 TabBar 遮挡最后内容。

## Risks / Trade-offs

- 自定义 `PoseOverlayView.verticalOffset` 仅用于演示数据；真实摄像头模式偏移为 0，需在真机验证摄像头画面与骨架仍对齐。
- 新增 SwiftData 可选字段依赖轻量迁移；已有模拟器旧数据在升级安装后可直接启动并显示“峰值 无数据”，已在模拟器实测。
- 自定义按钮样式不再使用系统 `.borderedProminent` 的 Liquid Glass 材质，但保持胶囊形态、语义色与深浅色对比度；系统语义色仍用于卡片、TabBar、Picker、表单等主体。
- `.task` 自动隐藏保存提示与 `onDisappear` 停止逻辑保持简单，不引入全局 Toast 管理。

## Migration / Verification

- 旧数据兼容：可选字段 `peakHeadForwardRatio` 迁移为 nil；`MonitoringSessionRecorder` 新会话写入头前倾比峰值。
- 验证：63 单元测试 / 15 suites + 2 UI tests 全量通过；模拟器重新导出浅色、深色与 390/402/440pt 截图；真机 AR/摄像头/Siri 仍为后续真机验收项。
