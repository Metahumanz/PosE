# Proposal

## Why

Phase 1–4 已完成监测、环境测量、确定性统计与智能分析、Siri/App Intents，但在模拟器走查中发现仍偏“工程原型”：监测页顶部两张大卡片遮挡骨架主体且演示标识与提示重复、校准中状态与“未检测到人体”矛盾、悬浮 TabBar 遮挡滚动底部内容、监测历史折行拥挤且颈部前倾峰值误用躯干角、测量项目第 5 项被横向截断、测量历史暴露世界坐标、分析页提示重复且图表可读性不足、禁用与次要按钮对比度偏低。

本轮按用户确认的“方向 A”实施体验优化，不新增核心功能、不改变四个 Tab 结构与数据流，保留原生 SwiftUI / iOS 27 Liquid Glass / 系统语义色与演示数据源，并为颈部前倾峰值做最小必要的可选字段补充。

## What Changes

- **监测页**：
  - 顶部改为紧凑状态条（状态、校准状态、单一“演示数据源 · 模拟关键点”徽标、可折叠诊断区）；输入源、演示场景菜单、校准与进度/侧面引导收进底部控制区。
  - 校准中状态显示“校准中 · x/20 帧”，不再显示“未检测到人体”；无有效帧时诊断指标显示 `—`。
  - 演示数据源骨架整体下移，避免头部被导航栏/状态条遮挡；摄像头叠加逻辑保持不变。
  - 结束监测后显示“本次会话已保存 · 查看记录”反馈条；未开始时显示“未开始监测”。
- **异常峰值与数据模型（最小调整）**：
  - `AbnormalEpisodeInfo` / `PostureEpisodeRecord` 新增可选 `peakHeadForwardRatio`；状态机分别跟踪躯干角峰值与头前倾比峰值。
  - 颈部前倾片段展示头前倾比峰值，躯干倾斜展示角度峰值；旧记录缺少对应指标时如实显示“峰值 无数据”。
- **监测历史**：
  - 移除总帧数，改为“标准 / 疑似 / 确认 / 无人·检测”四项实际时长网格，突出总时长、确认次数与异常片段（类别、持续时间、峰值）。
- **测量页与历史**：
  - 5 个项目改为 3 + 2 两行自适应等宽按钮，全部项目在 390/402/440pt 宽度可见可点不截断。
  - 未选项目时测点弱化，点击提示“请先选择要测量的项目”。
  - 主/次/禁用按钮统一对比度与层级。
  - 测量历史主列表移除世界坐标，改为可读点位摘要（如“地面 → 桌面”），新增详情页保留三维坐标与“不参与跨会话比较”说明。
- **分析页**：
  - 本地/云端模型选择改为紧凑菜单（详细配置保留在设置页）。
  - 移除重复告警与重复禁用说明，合并为单一阻塞原因；模拟来源仅保留在顶部徽章与报告卡片；精简隐私说明。
  - 范围控制合并为一行；统计、趋势、图表紧凑化并同屏呈现；图表单位移至标题行，X 轴使用短日期标签；滚动底部预留 TabBar 安全空间；环境摘要单记录显示“首次记录”。
  - 模拟器端侧模型不可用原因明确为“模拟器不支持端侧 Foundation Models”。
- **设置页**：
  - 精简云端配置说明与 API Key 状态文案；表单底部预留 TabBar 安全空间。
- **测试与交付**：
  - 新增/更新单元与 UI 测试并全量回归；重新导出浅色、深色及 iPhone 17e / 18 Pro / 17 Pro Max 核心界面截图；更新本变更规格并归档。

## Capabilities

### Modified Capabilities

- `posture-monitoring`：监测页状态条/底部控制区/诊断折叠/单一演示标识、校准状态一致、结束保存反馈、历史展示与峰值口径。
- `environment-measurement`：两行项目选择、未选项目点选反馈、历史主列表去坐标与详情保留坐标。
- `feedback-insights`：分析页模型快捷菜单与提示收敛、图表短日期与底部安全区、环境摘要“首次记录”、模拟器本地模型原因说明。

## Impact

- 代码：
  - `Posture/Domain/PostureStateMachine.swift`
  - `Posture/Core/Persistence/MonitoringSessionModels.swift`
  - `Posture/Core/Persistence/MonitoringSessionRecorder.swift`
  - `Posture/Features/PostureMonitor/{PostureMonitorScreen,PoseOverlayView,MonitoringHistoryView}.swift`
  - `Posture/Domain/MeasurementModels.swift`
  - `Posture/Features/EnvironmentMeasure/{EnvironmentMeasureScreen,EnvironmentMeasureViewModel,SimulatedSpaceView,MeasurementHistoryView}.swift`
  - `Posture/Features/AIAnalysis/{AIAnalysisScreen,AIAnalysisViewModel,AnalysisReportProviders}.swift`
  - `Posture/Features/Settings/SettingsScreen.swift`
- 数据：SwiftData `PostureEpisodeRecord` 新增可选字段 `peakHeadForwardRatio`（轻量迁移，不删除旧字段与旧记录）。
- 测试：`PostureTests/{PostureStateMachineTests,MonitoringSessionRecorderTests,EnvironmentMeasureFlowTests}.swift`、`PostureUITests/MeasurementFlowUITests.swift`。
- 不涉及：新增 Tab/核心功能、Siri/App Intents 行为、云端上传范围、正式 App 名称。
