# siri-integration Specification

## Purpose
通过 App Intents、App Shortcuts 与 iOS 27.3 Siri AI Tools，让用户用自然语言调用应用功能、查询监测报告并修改设置。

## Requirements
### Requirement: 开始姿态监测
用户 SHALL 能通过 Siri 或快捷指令打开应用并进入姿态监测页面。

#### Scenario: 语音开始监测
- **WHEN** 用户说“用 Posture 开始监测坐姿”
- **THEN** 应用启动并选中“监测”Tab

### Requirement: 查询监测报告
用户 SHALL 能用自然语言查询最近一次坐姿监测结果、最近测距与提醒间隔；无记录时 MUST 如实说明“还没有记录”。

#### Scenario: 有监测记录
- **WHEN** 用户询问坐姿状态且本机存在最近记录
- **THEN** 系统返回监测时间、状态、躯干角、关键点数及提醒间隔

#### Scenario: 无记录
- **WHEN** 本机尚无监测记录
- **THEN** 系统如实告知没有记录，不返回虚构数据

### Requirement: 修改设置
用户 SHALL 能通过 Siri 修改坐姿提醒间隔，单位分钟，取值 MUST 限定在 1–120 范围内，超范围 MUST 被限制到边界值。

#### Scenario: 设置合法间隔
- **WHEN** 用户说“用 Posture 设置坐姿提醒间隔为 45 分钟”
- **THEN** 提醒间隔保存为 45 分钟并返回确认

#### Scenario: 越界输入
- **WHEN** 用户设置 0 或 999 分钟
- **THEN** 系统分别限制为 1 或 120 分钟并返回实际生效值

### Requirement: Siri AI 工具集成
在 iOS 27.3 及以上系统中，核心 App Intent SHALL 通过 `@AppIntent(.tool)` 暴露为 Siri AI Tool，并 MUST 提供标题、描述与参数说明等元数据。

#### Scenario: 真机 Siri 调用自定义工具
- **WHEN** 用户在支持 Siri AI 的 iOS 27.3 真机上用自然语言请求查询坐姿状态或设置提醒间隔
- **THEN** Siri 识别并调用对应 Intent，返回正确结果

### Requirement: App Shortcuts 注册
核心指令 SHALL 通过 AppShortcutsProvider 注册，快捷短语 MUST 包含应用名称占位符，以便系统“零配置”发现。

#### Scenario: 快捷指令 App 可见
- **WHEN** 用户在“快捷指令”App 中查看 Posture
- **THEN** 可见开始姿态监测、查询坐姿状态、设置提醒间隔三个动作
