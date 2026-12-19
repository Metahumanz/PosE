# Tasks

- [x] 1.1 分析 `PostureClassifier` 与 `CalibrationCollector` 中头颈/躯干依赖，确定髋部不可见时的通用肩宽尺度与可用性模型
- [x] 1.2 改造 `PostureClassifier`：头颈/躯干指标分开计算与可用性、仅全部指标不可算才 `insufficientData`、保留完整人体原公式
- [x] 1.3 改造 `CalibrationCollector`：头颈/躯干样本独立累计与局部校准基准
- [x] 1.4 扩展 `PostureStateMachine` 局部正常状态并保留时间去抖/异常片段/提醒；会话记录局部正常时长
- [x] 1.5 更新监测页诊断“未评估”、状态与校准摘要、设置页未评估基准与视角/校准引导
- [x] 1.6 更新预处理过滤并重新生成办公场景 JSON，接入 `office_desk` 默认场景与素材许可
- [x] 1.7 补充部分人体可见、髋部遮挡、低置信度、局部指标不可用与场景测试
- [x] 1.8 用生产 Vision 管线重验两段 Pexels 视频并归档输出/标注图/模拟器截图与验证报告
- [x] 1.9 全量测试回归、更新 Phase 5B 文档与 `README.md`/`openspec/project.md`
- [x] 1.10 安装最新构建到模拟器并保持 DeviceHub 前台运行等待人工体验
