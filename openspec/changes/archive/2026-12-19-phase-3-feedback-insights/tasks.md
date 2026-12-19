# Tasks

## 1. 统计与上下文领域层
- [x] 1.1 `InsightsModels.swift`：来源分类、今日/近七日确定性统计、趋势、七日分桶、环境摘要（仅数值）
- [x] 1.2 `AnalysisModels.swift`：结构化上下文与构建器、提示词、报告内容、云端配置与端点校验
- [x] 1.3 `InsightsRecordAdapters.swift`：SwiftData 记录到统计输入的适配

## 2. 模型、配置与提醒
- [x] 2.1 `KeychainStore`：API Key 保存 / 读取 / 删除
- [x] 2.2 `AppSettings` / `SharedDefaults`：模型来源、云端 Base URL / 模型、提醒文案风格（API Key 仅 Keychain）
- [x] 2.3 `LocalFoundationModelProvider`（Foundation Models 结构化输出）
- [x] 2.4 `OpenAICompatibleProvider`（OpenAI 兼容 API，结构化 JSON 解析与错误分类）
- [x] 2.5 四种提醒文案风格并接入 `PoseMonitorViewModel`

## 3. UI
- [x] 3.1 `AIAnalysisViewModel`：重算、阻塞原因、手动生成 / 重新生成
- [x] 3.2 智能分析页：统计范围、统计卡片、趋势、Swift Charts 图表、环境摘要、AI 综合分析卡片与报告展示
- [x] 3.3 设置页：文案风格选择与示例、云端模型配置与校验提示

## 4. 测试与验证
- [x] 4.1 单元测试：统计窗口/来源分离/无人时段/趋势/环境摘要/上下文/格式化/文案风格
- [x] 4.2 单元测试：云端 provider（URLProtocol 模拟成功、401、非 JSON、缺配置、网络错误、解析）与 Keychain
- [x] 4.3 单元测试：ViewModel 来源周期切换、生成与重新生成、无数据与失败路径
- [x] 4.4 模拟器单元测试全通过（49 tests / 12 suites）
- [x] 4.5 模拟器 UI 测试：分析页来源/周期切换、来源标识、生成入口、设置页四种文案风格，并通过截图核对布局
- [ ] 4.6 真机验证：Foundation Models 结构化输出；真实云端服务（用户配置后）调用（待验证，不阻塞）
