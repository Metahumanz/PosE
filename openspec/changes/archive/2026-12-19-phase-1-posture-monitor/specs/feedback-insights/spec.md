## MODIFIED Requirements

### Requirement: 个性化提醒设置
用户 SHALL 能设置提醒间隔（5–120 分钟）与语音提醒开关，设置 MUST 在应用重启后保留，并 MUST 可被 Siri 读取与修改；设置页 SHALL 同步展示当前值。

#### Scenario: 修改提醒间隔
- **WHEN** 用户在设置页或通过 Siri 修改提醒间隔
- **THEN** 新值立即生效并在重启后保持

#### Scenario: 切换语音提醒开关
- **WHEN** 用户在设置页关闭或开启“语音提醒”
- **THEN** 开关状态立即生效并在重启后保持
