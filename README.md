# Posture（Phase 5A）

原生 iOS 个人坐姿及工作环境管理应用。Phase 0 完成工程骨架与四项技术验证（真机验证后置）；Phase 1 完成模拟器优先的姿态监测业务（输入源抽象、个人校准、姿态分类、持续时间状态机、TTS 语音提醒、SwiftData 监测会话）。
Phase 2 完成 AR 工作环境测量：5 类手动测量项目（地面基准点、桌面高度、座椅高度、显示器相对桌面高度、坐姿位置到显示器水平距离）、真实 ARKit 与明确标识的模拟空间数据源共享计算与会话逻辑、SwiftData 测量记录与历史页、侧面拍摄引导与监测实际时长统计。
Phase 3 完成智能分析与个性化反馈：今日 / 近七日确定性统计（有效监测时长、参考姿态占比、异常时长、提醒次数与趋势，Swift Charts 可视化）、真实与模拟记录分开统计、环境摘要与数值趋势、结构化上下文与本地 Foundation Models 结构化输出报告、OpenAI 兼容云端模型（模型 / Base URL / API Key，Keychain 保存）、温柔 / 严厉 / 幽默 / 简洁四种提醒文案风格。
Phase 4 完成 Siri 深度集成（27.2 兼容实现）：开始/结束监测页面衔接、查询今日/昨日/近七日姿态统计摘要、按测量项目查询最新环境测量、修改提醒间隔/文案风格/语音开关、打开 AR 环境测量、综合摘要（App Skill 兼容）、9 项 App Shortcuts，并让提醒间隔作为语音提醒最小间隔实际生效。
Phase 5A 完成产品体验优化（方向 A，不新增功能与四 Tab 结构）：监测页紧凑状态条/底部控制区/折叠诊断/单一演示标识/保存反馈，颈部前倾峰值改存头前倾比并兼容旧记录，监测与测量历史精简（主列表去世界坐标、详情保留），测量项目两行自适应，分析页紧凑模型菜单与提示收敛，悬浮 TabBar 底部安全区与按钮对比度修复。
iOS 27.3 ToolIntent / `@AppIntent(.tool)`、App Skill 正式注册与真机 Siri 联调、Foundation Models 真实生成、真实云端服务调用、真实 ARKit 空间追踪与精度仍为待升级/真机验收项。

## 环境要求

- Xcode 27.3（iOS 27.3 SDK，`@AppIntent(.tool)` / `ToolIntent` 需要）
- 真机：iPhone 15 Pro（iOS 27.3，已启用 Apple Intelligence / 新版 Siri AI）
- 工具：XcodeGen（工程文件由 `project.yml` 生成）、OpenSpec CLI

## 常用命令

```bash
# 重新生成工程（修改 project.yml 或增删文件后）
xcodegen generate --spec project.yml

# 模拟器构建
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/PostureDerivedData \
  CODE_SIGNING_ALLOWED=NO build

# 模拟器单元测试（需先创建并启动 iOS 27 模拟器）
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=Posture iPhone 18 Pro' \
  -derivedDataPath /tmp/PostureDerivedData test

# 真机安装（连接并解锁 iPhone 后，先确认设备已配对）
xcodebuild -project Posture.xcodeproj -scheme Posture -destination 'platform=iOS,id=<UDID>' \
  -derivedDataPath /tmp/PostureDerivedData build
xcrun devicectl device install app --device <UDID> \
  /tmp/PostureDerivedData/Build/Products/Debug-iphoneos/Posture.app

# 规格校验
openspec validate --specs && openspec validate phase-0-foundation
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-1-posture-monitor
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-2-environment-measurement
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-3-feedback-insights
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-4-siri-ai-integration
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-5a-product-polish

# 真实图片 / 测试视频算法验证（macOS 宿主，复用生产源码）
./Scripts/verify_pose_pipeline.sh

# 仅运行单元测试 / 仅运行模拟器 UI 测试
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=Posture iPhone 18 Pro' \
  -derivedDataPath /tmp/PostureDerivedData -only-testing:PostureTests test
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=Posture iPhone 18 Pro' \
  -derivedDataPath /tmp/PostureDerivedData -only-testing:PostureUITests test
```

## 验证分层

- 模拟器单元测试：分类器、校准、状态机、演示序列、测量领域与流程、SwiftData 内存持久化、确定性统计与环境摘要、分析上下文、云端 provider（URLProtocol 模拟）与 Keychain、ViewModel 流程、Siri Intent 服务（时间范围/来源隔离/测量项目/综合摘要/设置修改/路由指令/默认参数/App Shortcuts 数量）与提醒间隔节流；iOS 模拟器无 Vision 人体姿态计算设备，两项 Vision 测试在模拟器自动跳过、真机启用。
- 实际算法验证：`Scripts/verify_pose_pipeline.sh` 用真实图片（PoseMon 开源样本，见 `PostureTests/Fixtures/NOTICE.txt`）与由其合成的测试视频跑生产 Vision 适配层 + 分类器。
- 模拟器 UI 测试：`PostureUITests` 覆盖模拟空间测量完整流程（5 项全部可见可点、未选项目点选反馈、测量→保存→历史主列表无坐标→详情保留坐标→重测→再保存）及分析页（真实/模拟来源切换、今日/近七日、生成入口、设置页四种文案风格）。
- 模拟器 UI：默认使用带“演示数据源 · 模拟关键点”标识的演示输入，自动循环标准/颈部前倾/躯干倾斜/无人场景。
- 真机验证：待验证（不阻塞开发），包括 Foundation Models 结构化输出、真实云端服务调用（需用户自行配置 OpenAI 兼容端点与 API Key，Keychain 保存）以及升级 Xcode 27.3 / iOS 27.3 后的 ToolIntent / `@AppIntent(.tool)` 工具标注、App Skill 注册与真机 Siri AI 联调。

## 文档

- 产品基线、架构、分阶段计划与调研结论：`openspec/project.md`
- 需求基线：`openspec/specs/`（posture-monitoring / environment-measurement / feedback-insights / siri-integration）
- Phase 5A 体验优化实施与验收（45 张浅色/深色/多尺寸截图）：`docs/phase-5a/体验评估报告.md` 与 `docs/phase-5a/screenshots/`
- Phase 0 变更：`openspec/changes/phase-0-foundation/`
- PoseMon（Apache 2.0）仅作设计参考，未复用其代码、模型与音频资产。
