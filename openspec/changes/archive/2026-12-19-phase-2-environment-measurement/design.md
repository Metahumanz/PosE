# Design

## Context

Phase 0 的 `ARMeasureContainer` 自己维护点位、计算欧氏距离与渲染；Phase 2 需要按测量项目区分高度/水平距离/基准点，并让模拟器在不依赖 ARKit 的情况下走通同一套业务流程。测量记录要成为 Phase 3 分析的结构化数据。

## Goals / Non-Goals

**Goals:**
- 一套领域逻辑（项目、计算、会话状态）同时服务真实 ARKit 与模拟空间数据源。
- 模拟器可完整体验测量、保存、查询、重测、取消。
- 结构化持久化测量记录与各状态实际时长。
- 轻量，不引入家具目标检测模型或第三方依赖。

**Non-Goals:**
- 不做家具目标检测、自动物体识别（用户手动选择测量项目）。
- 不在本轮实现 Phase 3 的智能分析报告（仅准备好结构化数据）。
- 不保证模拟点与真实 AR 空间坐标一致；真机追踪与精度待验证。

## Decisions

### 领域模型（`Posture/Domain/MeasurementModels.swift`）
- `MeasureItem` 五类：`groundReference`（1 点、`axis = .none`）、`deskHeight`/`chairHeight`/`monitorHeightFromDesk`（2 点、`.vertical`）、`sittingToMonitorDistance`（2 点、`.horizontal`）。每项有标题、图标、指导文案。
- `MeasurementCalculator.value`：`.vertical` 返回 `abs(end.y - start.y)`；`.horizontal` 返回 X/Z 平面距离 `sqrt(dx² + dz²)`；`.none` 返回 nil。
- `MeasurementSessionState`：`select` / `retry`（保留项目清空点位）/ `cancel`（同时清空项目）/ `addPoint`（完成后再次添加会先 `retry` 再从新点开始）。
- `SimulatedSpace`：地面 (0.70, 0, 0)、桌面 (0.75, 0.74, 0)、椅面 (0.15, 0.45, 0)、显示器 (0.85, 1.05, 0)、坐姿位置 (0.10, 1.10, 0)；对应预期值：桌面 74.0 cm、座椅 45.0 cm、显示器相对桌面 31.0 cm、坐姿到显示器水平 75.0 cm。

### 输入与渲染
- `ARMeasureContainer`：`points` 输入驱动 RealityKit 球体标记（首个黄色、第二个橙色）与圆柱连线；点击命中 `.estimatedPlane` 后通过 `onTap(SIMD3<Float>)` 回调世界坐标；未命中提示重试；追踪状态通过回调上报。
- `SimulatedSpaceView`：Canvas 绘制示意房间（地面、椅子、桌子、显示器）与已选点连线；5 个模拟点以按钮叠加，点击回调 `SimulatedSpacePoint.position`。
- `EnvironmentMeasureViewModel`（@MainActor @Observable）：默认模式模拟器为 `.simulated`、真机为 `.ar`（不支持 ARKit 时退回模拟）；管理会话状态、追踪文案、保存状态与错误；`save` 插入 `MeasurementRecord` 并 `context.save()`，成功后有值结果同步到 `AppSettings.recordMeasurement`。

### 持久化
- `MeasurementRecord`：`itemRawValue`、`valueMeters`（基准点为 nil）、`sourceRawValue`、`createdAt`、三维起终点（`startX/Y/Z`、可选 `endX/Y/Z`），提供 `item`、`source`、`startPoint`、`endPoint`、`formattedValue` 计算属性。
- 历史页 `MeasurementHistoryView` 用 `@Query` 按时间倒序展示项目、数值、来源、时间与点位摘要；空状态给出说明。
- `PostureApp.modelContainer` 与预览加入 `MeasurementRecord.self`。

### Phase 1 完善
- `MonitoringSessionRecord` 新增 `standardSeconds` / `suspectSeconds` / `confirmedSeconds` / `noPersonSeconds`（默认 0，兼容已有存储）；`MonitoringSessionRecorder.recordFrame(state:timestamp:)` 用相邻帧时间戳差值累计到对应状态，不依赖帧率；VM 传入 `frame.timestamp`。历史卡片展示各状态时长。
- 监测页摄像头模式新增“侧面拍摄更准确”引导卡片（耳朵/肩部/髋部同时入镜，正面主要识别躯干倾斜），校准卡片与底部提示同步强调侧面拍摄。

## Risks / Trade-offs

- iOS 模拟器无 ARKit 空间追踪：真实 AR 走查与精度验证后置真机；模拟数据源输出数值是预设值，不代表真实测量精度。
- 显示器相对桌面高度以“桌面点→显示器参考点”的竖直差计算，参考点由用户选择（底部或屏幕中心），历史记录保留点位坐标便于后续判断。
- 各状态时长按相邻帧时间差累计，首帧时长为 0；校准期间不计入状态时长，属于可接受近似。
- UI 测试依赖可访问性标识；已在按钮与结果文本上固定标识 `measure-item-*`、`space-point-*`、`measure-result`、`measure-save`、`measure-saved`、`measure-retry`、`measure-history`。
