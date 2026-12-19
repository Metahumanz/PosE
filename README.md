# Posture

> 正式产品名称：**PosE（Posture & Position Evaluation）**。当前工程名称与 App 显示名暂保留 **Posture**，正式品牌命名与 App 图标后续单独处理。

原生 iOS 个人坐姿及工作环境管理应用。Phase 0 完成工程骨架与四项技术验证（真机验证后置）；Phase 1 完成模拟器优先的姿态监测业务（输入源抽象、个人校准、姿态分类、持续时间状态机、TTS 语音提醒、SwiftData 监测会话）。
Phase 2 完成 AR 工作环境测量：5 类手动测量项目（地面基准点、桌面高度、座椅高度、显示器相对桌面高度、坐姿位置到显示器水平距离）、真实 ARKit 与明确标识的模拟空间数据源共享计算与会话逻辑、SwiftData 测量记录与历史页、侧面拍摄引导与监测实际时长统计。
Phase 3 完成智能分析与个性化反馈：今日 / 近七日确定性统计（有效监测时长、参考姿态占比、异常时长、确认异常次数与趋势，Swift Charts 可视化）、真实与模拟记录分开统计、环境摘要与数值趋势、结构化上下文与本地 Foundation Models 结构化输出报告、OpenAI 兼容云端模型（模型 / Base URL / API Key，Keychain 保存）、温柔 / 严厉 / 幽默 / 简洁四种提醒文案风格。
Phase 4 完成 Siri 深度集成：开始/结束监测页面衔接、查询今日/昨日/近七日姿态统计摘要、按测量项目查询最新环境测量、修改提醒间隔/文案风格/语音开关、打开 AR 环境测量、综合摘要查询（组合查询 Intent，非 App Skill）、9 项 App Shortcuts，并让提醒间隔作为语音提醒最小间隔实际生效；最终收尾补齐 iOS 27.3 `ToolIntent` 暴露与编译验证。
Phase 5A 完成产品体验优化（方向 A，不新增功能与四 Tab 结构）：监测页紧凑状态条/底部控制区/折叠诊断/单一演示标识/保存反馈，颈部前倾峰值改存头前倾比并兼容旧记录，监测与测量历史精简（主列表去世界坐标、详情保留），测量项目两行自适应，分析页紧凑模型菜单与提示收敛，悬浮 TabBar 底部安全区与按钮对比度修复。
Phase 5B 完成场景回放与模拟器产品验收（真机联调暂缓）：内置两段真实连续动作坐姿场景（Mixkit 素材，记录来源/许可），macOS Vision 复用生产源码预处理为仅含时间戳与人体关键点的 JSON（不含预设分类）；iOS 模拟器同步播放视频与关键点并循环回放，完全复用正式校准、姿态分类、状态机、语音提醒与记录逻辑；照片模拟空间改用真实办公环境照片 + 照片锚点模拟测点并保留完整测量交互；保留合成骨架 `.demo` 作为可重复自动化测试数据源；场景回放与照片模拟空间记录明确标注来源并只计入模拟统计，不混入真实使用数据。
Phase 5B.1 完成 Pexels 办公素材检查与同场景校准隔离：实测 Pexels #9883925（背侧、坐姿髋部低置信）与 #5271737（正面近景、髋部完全未入镜）均无法通过正式 `PostureClassifier` 生成指标或完成校准，按“不调整阈值、不伪造结果、不拼接素材”原则未新增/替换办公场景、未改默认场景；同时补齐回放校准上下文隔离，同一场景内校准生效、切换场景（不同人物/机位）或输入源时清除校准；模拟器前台窗口（Xcode 27.3 DeviceHub）保持应用运行等待体验反馈。详见 `docs/phase-5b.1/素材检查报告.md`。
Phase 5B.2 完成办公场景部分人体可见性适配：解除头颈指标对髋部/躯干长度的依赖，头颈与躯干可用性分开判断；髋部遮挡时采用肩宽通用比例（1.35）估算尺度并支持头颈监测与仅头颈校准；仅局部正常时明确显示“未评估”（如“头颈姿态良好 · 躯干未评估”），只有全部有效指标均不可计算才进入整体数据不足；保留完整人体原公式/阈值、3s/6s/1.5s 时间去抖、校准上下文隔离与合成骨架。重验两段 Pexels 视频：`#5271737` 现可全程局部头颈监测与校准，原样接入为默认办公场景“办公桌笔记本”（`office_desk`）；`#9883925` 坐姿段亦不再整体数据不足，但背侧视角不适合判断前后前倾，仅记录验证边界未加入推荐场景。更新侧面/斜侧面/正面拍摄与校准引导，新增部分可见、髋部遮挡、低置信度和局部指标测试。详见 `docs/phase-5b.2/验证报告.md`。
最终收尾（Phase 5B.2 后，不新增产品功能）：修复校准结束瞬间短暂显示“未检测到人体”（校准完成当帧立即使用新基准分类，取消/失败回到“检测中”，不修改分类器与状态机核心规则）；核实实际环境为 Xcode 27.3（27C47）/ iPhoneOS 与 iPhoneSimulator SDK 27.3、模拟器运行时 iOS 27.0，工程最低部署版本保持 iOS 27.0；为 7 个查询/设置/综合摘要 Intent 增加 iOS 27.3 可用性受限的 `ToolIntent` 一致性（与 `@AppIntent(.tool)` 宏的工具一致性等价，避免破坏 iOS 27.0 上 App Shortcuts），编译与元数据提取通过；核对云端模型配置入口（真实云端报告生成因未提供有效 API 配置而跳过）；完成最终构建、回归测试与交付文档。详见 `docs/final/最终交付说明.md`。
独立审查缺陷修复（最终冻结，不新增功能）：修复真实摄像头正常无人帧发出与检测异常区分、AI 报告异步请求版本/上下文隔离、校准连续样本与校准期间计时/异常收尾、监测会话保存结果与界面反馈；区分异常片段结束与真正恢复语音；统一“确认异常次数”文案；为 Siri 最近姿态与测距快照补充真实/模拟/来源未知标记；统一本地/云端报告清理空白后 3–5 条有效建议校验；Keychain 更新优先 `SecItemUpdate` 并保留旧密钥；完整/局部人体统一头点几何有效性检查；补齐 PoseMon Apache-2.0 完整许可证文本与素材范围引用。现有 10 个 App Intent、9 个 App Shortcuts、7 个 ToolIntent 与最低部署版本 iOS 27.0 保持不变。
本课程作业仅完成模拟器构建、自动化测试、macOS Vision 实际算法验证与模拟器人工验收；真机验证（真机摄像头+Vision、ARKit 空间追踪与精度、Foundation Models 端侧真实生成、真实云端报告、真机 Siri AI Tool 调用）尚未进行。当前 SDK 未提供公开 App Skill 注册 API，因此未注册、也不将组合查询 Intent 宣称为 App Skill。

## 环境要求

- Xcode 27.3（实际 `xcodebuild -version`：Xcode 27.3 / Build 27C47；iPhoneOS 与 iPhoneSimulator SDK 均为 27.3；工程最低部署版本 iOS 27.0）
- 模拟器：`Posture iPhone 18 Pro`（iOS 27.0 runtime，UDID `140A531C-E952-41A6-89D3-76FBC6913A90`）；Xcode 27.3 的模拟器前台窗口为 `DeviceHub.app`
- 真机：iPhone 15 Pro（iOS 27.3，已启用 Apple Intelligence / 新版 Siri AI）——本阶段未进行真机联调
- 工具：XcodeGen（工程文件由 `project.yml` 生成）、OpenSpec CLI；除项目原有工具链外本轮未安装任何新软件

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
# 已完成并归档：openspec/changes/archive/2026-12-19-phase-5b-scene-replay
# 已完成并归档：openspec/changes/archive/2026-12-20-phase-5b1-calibration-scope
# 已完成并归档：openspec/changes/archive/2026-12-20-phase-5b2-partial-visibility

# 真实图片 / 测试视频算法验证（macOS 宿主，复用生产源码）
./Scripts/verify_pose_pipeline.sh

# 场景回放预处理（macOS Vision，复用生产 VideoPoseProcessor；输出仅含时间戳与关键点）
./Scripts/preprocess_replay_scene.sh <video.mp4> <output.pose.json> <sceneID> <title> <subtitle>

# 仅运行单元测试 / 仅运行模拟器 UI 测试
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=Posture iPhone 18 Pro' \
  -derivedDataPath /tmp/PostureDerivedData -only-testing:PostureTests test
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=Posture iPhone 18 Pro' \
  -derivedDataPath /tmp/PostureDerivedData -only-testing:PostureUITests test
```

## 验证分层

> 严格区分：自动化测试（模拟器单元/UI 测试）≠ macOS Vision 实际算法验证（宿主进程跑生产 Vision 源码与真实/真实素材视频）≠ 模拟器人工验收（用户已抽查）≠ 真机验证（尚未进行）。

- 模拟器单元测试（**99 tests / 18 suites，97 通过、2 项既有 Vision 测试在模拟器自动跳过、0 失败**）：既有分类器/局部校准/状态机/回放/照片空间/测量/SwiftData/统计/云端 provider/Keychain/Siri Intent/提醒节流测试全部保留；本轮新增摄像头无人帧与检测异常、前倾-离开-重入镜有效时长、延迟 provider 竞态（来源/周期/模型/记录变化）、校准连续性与暂停计时/异常只收尾一次、保存成功与失败注入、快照来源未知、强制收尾不播报恢复、统一 3–5 条建议校验、完整人体头点几何检查等回归；iOS 27.3 `ToolIntent` 一致性编译分支继续通过；真机启用两项 Vision 测试。
- 实际算法验证（macOS 宿主）：`Scripts/verify_pose_pipeline.sh` 用真实图片（PoseMon 开源样本，见 `PostureTests/Fixtures/NOTICE.txt`）与由其合成的测试视频跑生产 Vision 适配层 + 分类器；`Scripts/preprocess_replay_scene.sh` 在 macOS 宿主对真实连续动作视频跑生产 Vision 预处理并生成场景关键点 JSON；Phase 5B.2 重验 Pexels #5271737（290/290 帧仅头颈、可校准无异常）与 #9883925（坐姿段 1632 帧仅头颈；背侧视角未加入推荐场景），详见 `docs/phase-5b.2/验证报告.md`。
- 模拟器 UI 测试：`PostureUITests` 2 项通过，覆盖照片模拟空间测量完整流程（5 项全部可见可点、未选项目点选反馈、测量→保存→历史主列表无坐标→详情保留坐标→重测→再保存）及分析页（真实/模拟来源切换、今日/近七日、生成入口、设置页四种文案风格）。
- 真实保存反馈验证：`MonitoringSessionRecorder` 使用隔离内存容器与可控保存失败注入，验证成功返回成功、失败返回失败且不写库/不误报；监测页仅在 `stop()` 返回成功时显示“本次会话已保存”，失败显示明确失败信息。
- 模拟器人工验收：用户已完成 Phase 5B.2 一轮人工抽查；默认进入“场景回放 → 办公桌笔记本”（Pexels #5271737，髋部遮挡时仅评估头颈：显示“头颈姿态良好 · 躯干未评估”，诊断区躯干角“未评估”，校准后“已校准 · 仅头颈”），可切换“长椅看手机”（完整人体）、“瘫坐后仰”（触发正式状态机确认异常与语音提醒）与“合成骨架”（固定 10 fps 可重复模拟关键点）；照片模拟空间使用真实办公照片 + 模拟测点；真机默认仍为摄像头与 AR 测量。
- 最终收尾验证：修复了校准结束短暂“未检测到人体”，新增单元测试通过；Xcode 27.3 / SDK 27.3 下 7 个查询/设置/综合摘要 Intent 的 iOS 27.3 `ToolIntent` 一致性编译通过，App Intents 元数据提取通过；云端模型配置入口（设置 → AI 分析模型 → 云端：Base URL / 模型名称 / API Key Keychain、校验提示；分析页模型来源菜单与生成阻塞提示）经代码检查与既有 URLProtocol/Keychain 测试覆盖，**真实云端报告生成未执行（未提供有效 API 配置，未索取或上传密钥）**。
- 真机/未验证项：真机摄像头 + Vision 实时识别、ARKit 空间追踪与测量精度、Foundation Models 端侧真实生成、真实云端报告生成、真机 Siri AI Tool 自然语言调用均尚未进行；SDK 无公开 App Skill 注册 API，未注册也不宣称 App Skill。

## 文档

- 最终交付说明（课程技术要求对应关系、运行指南、开源素材声明、验证结果与待验证项）：`docs/final/最终交付说明.md`
- 内部开发记录（模拟器相机权限处理经过，不计入最终交付说明正文）：`docs/final/开发记录-模拟器相机权限.md`
- 产品基线、架构、分阶段计划、决策与调研结论：`openspec/project.md`
- 需求基线：`openspec/specs/`（posture-monitoring / environment-measurement / feedback-insights / siri-integration）
- Phase 5A 体验优化实施与验收（45 张浅色/深色/多尺寸截图）：`docs/phase-5a/体验评估报告.md` 与 `docs/phase-5a/screenshots/`
- Phase 5B 场景回放与模拟空间体验说明（素材来源/许可、完整体验流程、截图）：`docs/phase-5b/场景回放与模拟空间体验说明.md`、`Posture/Resources/Scenes/CREDITS.txt`
- Phase 5B.1 素材检查与同场景校准隔离报告（Pexels #9883925/#5271737 检查结论、Vision 实际输出与标注图）：`docs/phase-5b.1/素材检查报告.md`
- Phase 5B.2 办公场景部分人体可见性适配报告（局部头颈/躯干可用性、两段 Pexels 重验输出、模拟器截图）：`docs/phase-5b.2/验证报告.md`
- Phase 0 变更：`openspec/changes/phase-0-foundation/`
- PoseMon（Apache 2.0）仅作设计参考与真实照片测试/场景素材，未复用其代码、模型与音频资产；Apache License 2.0 完整许可证全文随附于 `PostureTests/Fixtures/PoseMon-LICENSE-Apache-2.0.txt` 与 `Posture/Resources/Scenes/PoseMon-LICENSE-Apache-2.0.txt`，适用范围见 NOTICE/CREDITS；场景回放视频来自 Mixkit（Mixkit Stock Video Free License，素材编号 #4899、#49537）与 Pexels（Pexels License，素材编号 #5271737）。
