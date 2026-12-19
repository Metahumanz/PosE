# Tasks

## 1. 领域与持久化
- [x] 1.1 `MeasurementModels.swift`：5 类测量项目、`MeasurementCalculator`、`MeasurementSessionState`、`SimulatedSpace`
- [x] 1.2 `MeasurementRecord`（SwiftData）：项目、数值、来源、三维起终点、时间、格式化属性
- [x] 1.3 `PostureApp` / 预览容器加入 `MeasurementRecord`

## 2. 测量 UI 与数据源
- [x] 2.1 `EnvironmentMeasureViewModel`：模式切换（模拟器默认模拟空间）、项目选择、点选、重测、取消、保存
- [x] 2.2 `ARMeasureContainer` 重构：外部点位驱动标记/连线，命中表面回调世界坐标，追踪状态回调
- [x] 2.3 `SimulatedSpaceView`：示意房间 + 5 个可点选模拟测点 + 选中点位连线
- [x] 2.4 `EnvironmentMeasureScreen` 重构：模拟标识/模式切换、项目横向选择、指导文案、场景区、过程/结果卡片
- [x] 2.5 `MeasurementHistoryView`：历史记录列表、数值/基准点、来源、时间、点位摘要、空状态

## 3. Phase 1 完善
- [x] 3.1 监测会话新增各状态实际持续秒数，`recordFrame(state:timestamp:)` 按时间戳差值累计并在历史展示
- [x] 3.2 监测页摄像头模式新增侧面拍摄引导卡片，校准卡片与底部提示同步更新

## 4. 测试与验证
- [x] 4.1 单元测试：测量项目/计算/模拟空间数值/会话生命周期/格式化
- [x] 4.2 业务流程测试（SwiftData 内存）：测量 → 保存 → 查询 → 重复保存不重复 → 取消/重测 → 再次保存
- [x] 4.3 更新监测时长持久化测试（实际秒数断言）
- [x] 4.4 模拟器单元测试全通过（31 tests / 8 suites）
- [x] 4.5 新增 XCUITest UI 测试：模拟器完整流程（选择项目 → 点选测点 → 74.0 厘米 → 保存 → 查看历史 → 重测 → 再次保存），通过并导出截图核对布局
- [ ] 4.6 真机验证：真实 ARKit 空间追踪与测量精度（待验证，不阻塞）
