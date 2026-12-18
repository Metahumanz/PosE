# feedback-insights Specification

## Purpose
在本地记录监测与测量数据，提供历史统计、个性化提醒设置和基于端侧模型的智能分析，并提供可替换、需用户显式开启的云端模型接口。

## Requirements

### Requirement: 本地监测记录
系统 SHALL 在本机记录坐姿监测结果（时间、状态、关键点数、躯干角）与环境测量结果，并在历史统计中按时间范围汇总。

#### Scenario: 查看最近一次结果
- **WHEN** 用户完成一次监测或测量
- **THEN** 设置页与分析页显示最近一次结果

#### Scenario: 历史统计
- **WHEN** 用户查看历史统计
- **THEN** 系统按时间范围展示正常/异常时长或次数统计

### Requirement: 个性化提醒设置
用户 SHALL 能设置提醒间隔（5–120 分钟）与语音提醒开关，设置 MUST 在应用重启后保留，并 MUST 可被 Siri 读取与修改；设置页 SHALL 同步展示当前值。

#### Scenario: 修改提醒间隔
- **WHEN** 用户在设置页或通过 Siri 修改提醒间隔
- **THEN** 新值立即生效并在重启后保持

#### Scenario: 切换语音提醒开关
- **WHEN** 用户在设置页关闭或开启“语音提醒”
- **THEN** 开关状态立即生效并在重启后保持

### Requirement: 端侧 AI 分析
设备支持 Foundation Models 时，系统 SHALL 在端侧模型可用时基于本机汇总数据生成坐姿建议；模型不可用时 MUST 明示原因且 MUST NOT 阻止其他功能使用。

#### Scenario: 端侧模型可用
- **WHEN** 设备支持且已启用 Apple 智能，用户点击“生成姿态建议”
- **THEN** 系统调用端侧模型并展示生成结果

#### Scenario: 端侧模型不可用
- **WHEN** 设备不支持或模型未就绪
- **THEN** 系统显示不可用原因并禁用生成按钮，其他页面正常工作

### Requirement: 本地优先与可替换云端接口
摄像头画面 MUST NOT 上传；任何云端 AI 分析 MUST 默认关闭、由用户显式开启，且 MUST 通过可替换的抽象接口接入。

#### Scenario: 默认状态
- **WHEN** 用户首次安装并打开应用
- **THEN** 应用不产生任何网络上传行为
