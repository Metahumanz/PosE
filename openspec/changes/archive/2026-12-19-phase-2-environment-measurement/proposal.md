# Proposal

## Why

Phase 0 的测量页只能两点点选并显示三维直线距离，无法表达桌面高度、座椅高度、显示器相对桌面高度与坐姿到显示器的水平距离；真机 ARKit 仍是补充验收项，业务需要在模拟器上完整可测。同时 Phase 3 智能分析需要结构化的测量记录与按实际持续时间统计的监测数据，Phase 1 目前以帧数为主且缺少侧面拍摄引导。

## What Changes

- 领域层新增 `MeasureItem`（5 类测量项目）、`MeasurementCalculator`（竖直差值 / 水平面距离 / 基准点）、`MeasurementSessionState`（选择、点选、重测、取消、完成后再次点击自动重启）、`SimulatedSpace`（模拟三维测点）。
- 真实 ARKit 测量与模拟测量数据源共享同一套测量会话状态与计算逻辑：
  - `ARMeasureContainer` 改为受控视图（外部传入点位渲染标记与连线，点选命中表面后回调世界坐标）。
  - 新增 `SimulatedSpaceView` 示意场景，可点选“地面/桌面/椅面/显示器/坐姿位置”模拟测点，明确标识“模拟空间数据源 · 模拟点，非真实 AR 测量”。
- 新增 `EnvironmentMeasureViewModel` 管理模式切换（模拟器默认模拟空间、真机默认 AR）、项目选择、点位、保存与状态。
- 新增 SwiftData `MeasurementRecord`（项目、数值米、来源、三维起终点、时间）；保存后同步 `latestMeasurementMeters` 供 Siri/AI 使用；新增“测量记录”历史页。
- 测量页重构：模式切换/模拟标识、测量项目横向选择、指导文案、场景区、过程/结果卡片（保存、重测、取消）。
- Phase 1 完善：
  - 监测页前置摄像头模式新增“侧面拍摄引导”卡片与校准提示。
  - `MonitoringSessionRecord` 新增各状态实际持续秒数；`MonitoringSessionRecorder.recordFrame` 按帧时间戳差值累计时长；监测历史展示各状态时长。
- 测试：测量领域/计算/会话状态单元测试、测量业务流程（SwiftData 内存）测试、XCUITest 模拟器 UI 测试覆盖“测量 → 保存 → 查看历史 → 重新测量 → 再次保存”；监测时长测试更新。

## Capabilities

### New Capabilities

无（新增需求归入现有 `environment-measurement` 与 `posture-monitoring`）。

### Modified Capabilities

- `environment-measurement`：测量项目与计算规则、模拟空间数据源、测量记录持久化与历史；调整两点测量与重测/取消语义。
- `posture-monitoring`：侧面拍摄引导；监测会话统计改为按实际持续时间。

## Impact

- 代码：`Posture/Domain/MeasurementModels.swift`、`Posture/Core/Persistence/MeasurementRecord.swift`、`Posture/Features/EnvironmentMeasure/*`、`Posture/Core/Persistence/MonitoringSession*`、`Posture/Features/PostureMonitor/*`、`Posture/App/*`。
- 测试：`PostureTests/MeasurementDomainTests.swift`、`PostureTests/EnvironmentMeasureFlowTests.swift`、`PostureTests/MonitoringSessionRecorderTests.swift`、新增 `PostureUITests/MeasurementFlowUITests.swift` 与 `project.yml` 中的 UI Test target。
- 无第三方依赖；不新增家具目标检测模型。真实 ARKit 空间追踪与测量精度待真机验证。
