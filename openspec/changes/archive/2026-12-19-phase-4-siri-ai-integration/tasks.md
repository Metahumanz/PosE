# Tasks

## 1. 共享存储与路由衔接
- [x] 1.1 `PostureStore.shared` 供 App 与 App Intents 共享同一 SwiftData 容器
- [x] 1.2 `AppRouter` 增加开始/结束监测一次性指令与打开环境测量
- [x] 1.3 `PostureMonitorScreen` 消费路由指令，复用现有 `start/stop` 流程

## 2. 提醒间隔实际生效
- [x] 2.1 `VoiceReminderGate` 实现最小提醒间隔与恢复提示对应规则
- [x] 2.2 `PoseMonitorViewModel` 通过 `handleEvent(_:now:)` 接入门控与文案风格

## 3. Siri 查询与格式化
- [x] 3.1 `PostureStatsQueryPeriod`（今日/昨日/近七日）与 `SiriSummaryFormatter`
- [x] 3.2 `PostureIntentService` 复用 SwiftData、确定性统计与环境摘要
- [x] 3.3 `ReminderSettingsService` 复用 AppSettings/SharedDefaults
- [x] 3.4 AppEnum 扩展：来源、测量项目、时间范围、文案风格

## 4. App Intents 与 App Shortcuts
- [x] 4.1 开始/结束坐姿监测 Intent 与页面衔接
- [x] 4.2 查询今日/昨日/近七日姿态统计 Intent（真实默认，显式模拟）
- [x] 4.3 按测量项目查询最新环境测量 Intent（真实默认，显式模拟）
- [x] 4.4 修改提醒间隔/文案风格/语音开关 Intent
- [x] 4.5 打开 AR 环境测量 Intent
- [x] 4.6 综合摘要 Intent（App Skill 兼容实现）
- [x] 4.7 保留并扩展 App Shortcuts（9 项）

## 5. 测试与验证
- [x] 5.1 单元测试：姿态统计查询（今日/昨日/近七日、来源隔离、无记录）
- [x] 5.2 单元测试：环境测量查询（各项目、来源隔离、地面基准点、无记录）
- [x] 5.3 单元测试：综合摘要（真实/模拟分离、空数据）
- [x] 5.4 单元测试：提醒设置修改（间隔钳制、风格、语音开关、持久化）
- [x] 5.5 单元测试：路由指令、Intent 默认参数、App Shortcuts 数量
- [x] 5.6 单元测试：VoiceReminderGate 与 ViewModel 事件节流/风格集成
- [x] 5.7 模拟器全量测试通过（59 tests / 15 suites + 2 UI tests）
- [ ] 5.8 升级 Xcode 27.3 / iOS 27.3 SDK：为适合的 Intent 添加 `@AppIntent(.tool)` / ToolIntent 工具标注，SummarySkill 注册为 App Skill（待升级，不阻塞）
- [ ] 5.9 真机 Siri AI 自然语言调用联调（待升级与真机，不阻塞）
