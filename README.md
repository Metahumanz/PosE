# PosE

**Posture & Position Evaluation**

PosE — Posture & Position Evaluation

基于 Vision 人体姿态识别、ARKit 空间测量与 AI 智能分析的个人坐姿及工作环境健康管理应用。

---

## 1. 项目简介及名称含义

本项目为移动应用开发课程个人期末项目，验收目标为完整、可运行、可演示、技术实现真实、交付材料清晰。项目已完成功能冻结、独立复核与最终品牌更新，不再新增业务功能或扩大产品范围。

- **正式产品名称**：PosE
- **英文全称**：Posture & Position Evaluation
- **品牌完整表达**：PosE — Posture & Position Evaluation
- **名称含义**：PosE 同时对应英文 Pose（姿态），以及 Posture（坐姿）与 Position（空间位置）的评估，体现人体姿态识别与工作环境空间测量两大核心能力。
- **大小写规范**：正式品牌名严格写作 **PosE**，不写作 POSE、Pose、pose、Pos-E 等其他形式。
- **产品定位**：一款基于人体姿态识别、增强现实空间测量与智能分析的个人坐姿及工作环境健康管理应用。

### 关于内部工程名称 Posture

App 桌面与系统显示名称为 **PosE**，内部 Xcode 工程名称仍为 **Posture**。这是有意保留的设计，用于维持工程身份、签名配置、App Intents 标识与现有本地数据兼容性：

| 项目 | 当前值 | 说明 |
| --- | --- | --- |
| Xcode 工程 | `Posture.xcodeproj` | 使用 Posture.xcodeproj 打开工程 |
| Scheme | `Posture` | 使用 Posture Scheme 构建运行 |
| Target | `Posture`、`PostureTests`、`PostureUITests` | 内部工程标识，不重命名 |
| `PRODUCT_NAME` | `Posture` | 产物仍为 `Posture.app` |
| Bundle Identifier | `com.metahumanz.Posture` | 保持原有应用身份 |
| Swift 模块 | `Posture` | 保持源码模块与 Intent 类型标识 |
| App 显示名称 | `CFBundleDisplayName = PosE` | `project.yml` 与 `Posture/Info.plist` 同步 |
| 最低部署版本 | iOS 27.0 | 保持不变 |
| 签名配置 | Development Team `9MX9UVFPJK`，Automatic | 保持不变 |

SwiftData Schema 与存储路径、UserDefaults Key、Keychain Service/Account、场景 ID、素材文件名、校准上下文标识与 App Intent 类型名称均保持不变。请勿把内部 `Posture` 标识机械替换为 PosE。桌面仅显示 PosE，英文全称主要用于 README、交付说明与项目介绍。

---

## 2. 核心功能

- **姿态监测**：支持摄像头、内置场景回放与合成骨架输入；Vision 人体关键点识别、头颈/躯干可用性分开判断、个人校准（完整、仅头颈、仅躯干）与时间去抖状态机（疑似 3 秒、确认 6 秒、恢复 1.5 秒）；局部可见时明确显示“未评估”，如“头颈姿态良好 · 躯干未评估”。
- **异常判断与语音提醒**：区分疑似异常与确认异常，支持语音提醒开关、提醒间隔与温柔/严厉/幽默/简洁四种文案；确认异常提醒与真正恢复提示分离。
- **场景回放与合成骨架**：内置“办公桌笔记本”（默认，Pexels #5271737）、“长椅看手机”（Mixkit #4899）、“瘫坐后仰”（Mixkit #49537）与固定 10 fps 合成骨架；iOS 端复用正式校准、分类、状态机、提醒与记录逻辑，记录明确标注模拟来源。
- **环境测量**：5 类测量项目（地面基准点、桌面高度、座椅高度、显示器相对桌面高度、坐姿位置到显示器水平距离）；真机使用 ARKit 测量，模拟器使用真实办公照片与模拟三维测点的“照片模拟空间”，共享同一套测量计算、会话、保存、历史详情与重测逻辑。
- **智能分析**：今日/近七日确定性统计（有效监测时长、参考姿态占比、异常时长、确认异常次数）、Swift Charts 趋势图、环境摘要、真实/模拟记录分开统计；支持本地 Foundation Models 端侧模型与 OpenAI 兼容云端模型配置。
- **系统智能集成**：10 个 App Intent、9 项 App Shortcuts；iOS 27.3 起 7 个查询/设置/综合摘要 Intent 暴露 `ToolIntent` 一致性。未实现 App Skill，也不将综合查询 Intent 宣称为 App Skill。
- **隐私与数据**：摄像头画面仅在本机处理；API Key 仅保存在本机 Keychain；云端仅在用户主动配置后接收结构化统计与测量数值，不上传画面或关键点；真实与模拟数据分库统计、不混用。

---

## 3. 课程技术要求对应关系

| 技术域 | 项目实现 | 实际源码 / 文档路径 | 当前验证情况 |
| --- | --- | --- | --- |
| SwiftUI 界面与交互 | 底部四 Tab（监测/测量/分析/设置）、监测页紧凑状态条与折叠诊断、场景菜单、测量与历史界面、设置页 | `Posture/App/RootView.swift`、`Posture/Features/PostureMonitor/PostureMonitorScreen.swift`、`Posture/Features/AIAnalysis/AIAnalysisScreen.swift`、`Posture/Features/EnvironmentMeasure/EnvironmentMeasureScreen.swift`、`Posture/Features/Settings/SettingsScreen.swift` | 模拟器人工验收；4 Tab 启动冒烟测试；既有 2 项 UI 测试通过；真机未验证 |
| SwiftData / 本地持久化 | 姿态快照、监测会话与异常片段、环境测量项目、应用设置与校准基准；真实保存结果反馈 | `Posture/Core/Persistence/MonitoringSessionRecorder.swift`、`MonitoringSessionModels.swift`、`MeasurementRecord.swift`、`Posture/Core/AppSettings.swift` | 模拟器单元测试（隔离内存容器与可控保存失败注入）；模拟器验证；未做真机长期运行 |
| AVFoundation 摄像头与视频 | 前置摄像头逐帧采集、无人帧与检测异常区分、录制视频分析、场景回放视频播放 | `Posture/Features/PostureMonitor/CameraService.swift`、`CameraPoseFrameSource.swift`、`PoseDetection.swift`、`ReplayPoseFrameSource.swift`、`VideoPoseProcessor.swift` | 无人帧/异常分支由单元测试覆盖；场景回放与 macOS 宿主视频处理已验证；真机摄像头未验证 |
| Vision 人体关键点与姿态业务 | `DetectHumanBodyPoseRequest` 适配、骨架叠加、头颈/躯干指标解耦、完整与局部人体统一头点几何检查、连续校准、时间去抖状态机、异常收尾与恢复区分 | `Posture/Features/PostureMonitor/PoseDetection.swift`、`Posture/Domain/PostureClassifier.swift`、`CalibrationCollector.swift`、`PostureStateMachine.swift` | macOS 宿主用生产源码对真实图片/视频实际验证通过；模拟器 2 项 Vision 测试自动跳过；真机未验证 |
| ARKit / 工作环境测量 | 真实 ARKit 测量实现保留；模拟器使用真实办公照片 + 模拟三维测点完成测量、历史、详情、重测与来源标注 | `Posture/Features/EnvironmentMeasure/ARMeasureContainer.swift`、`EnvironmentMeasureViewModel.swift`、`SimulatedSpaceView.swift` | 测量计算测试、照片模拟空间 UI 测试与模拟器人工验收通过；真实 ARKit 空间追踪与精度未验证 |
| 本地语音与提醒反馈 | `AVSpeechSynthesizer` 本地语音、提醒间隔/语音开关/文案风格；确认异常提醒与真正恢复提示分离 | `Posture/Core/SpeechReminder.swift`、`Posture/Domain/PostureStateMachine.swift`、`Posture/Features/PostureMonitor/PoseMonitorViewModel.swift` | 单元测试覆盖节流/设置/事件收尾不误播恢复；模拟器回放场景人工验收；真机音频输出未验证 |
| 数据可视化 | Swift Charts 趋势/统计图、真实与模拟来源分离、统计文案统一为“确认异常次数” | `Posture/Features/AIAnalysis/AIAnalysisScreen.swift`、`Posture/Domain/InsightsModels.swift` | UI 测试与模拟器人工验收；未做真机性能验证 |
| App Intents / App Shortcuts / Siri AI Tools | 10 个自定义 Intent、9 项 App Shortcuts、Siri 查询/设置服务与来源隔离；iOS 27.3 起 7 个查询/设置/综合摘要 Intent 具备 `ToolIntent` 一致性；最近快照来源标记 | `Posture/Features/Siri/PostureIntents.swift`、`SiriIntentServices.swift`、`Posture/Domain/IntentQueryModels.swift` | 单元测试覆盖服务逻辑、查询、参数、来源隔离、快照来源标记与数量；Xcode 27.3 SDK 编译与构建产物元数据检查通过；真机 Siri 调用未验证；无公开 App Skill API，未注册/不宣称 |
| AI 分析：本地与云端 | 本地 Foundation Models 路径（模拟器不可用）；OpenAI 兼容云端配置（Base URL / 模型名称 / API Key Keychain）与报告生成；统一 3–5 条建议结构校验、异步请求版本隔离 | `Posture/Features/AIAnalysis/AIAnalysisViewModel.swift`、`AnalysisReportProviders.swift`、`AIAnalysisScreen.swift`、`Posture/Domain/AnalysisModels.swift`、`Posture/Core/KeychainStore.swift` | 配置校验、Keychain 更新优先 SecItemUpdate、请求构造、模拟响应解析、建议结构校验与延迟 provider 竞态测试通过；**真实云端报告生成未执行（未提供有效 API 配置）**；真机端侧模型未验证 |
| 隐私、安全与权限 | 画面与关键点本机处理；API Key 存 Keychain 不落日志；真实/模拟来源隔离；权限说明与前往设置入口 | `Posture/Core/KeychainStore.swift`、`Posture/Features/PostureMonitor/PoseMonitorViewModel.swift`、权限视图 | 代码检查与单元测试；模拟器权限状态见交付说明；真机权限流程未验证 |
| 工程化与文档 | XcodeGen 工程、OpenSpec 规格与归档、Phase 5A/5B/5B.1/5B.2 报告与截图、macOS Vision 预处理/验证脚本、最终交付文档与第三方许可全文 | `project.yml`、`openspec/`、`docs/`、`Scripts/`、`PostureTests/Fixtures/` | 最终构建、单元测试、OpenSpec 严格校验与品牌/图标/元数据检查通过 |

---

## 4. 功能实现与验证状态

> 严格区分：已实际运行验证、模拟器/模拟请求或自动化验证、尚未进行真实设备或真实服务验证、明确未实现或范围外能力。未验证能力不写作已运行通过，模拟结果不等同于真实设备测试。

| 功能 | 实现状态 | 验证方式 | 当前限制 |
| --- | --- | --- | --- |
| Vision 人体关键点识别 | 已实现 | macOS 真实图片及视频验证（`Scripts/verify_pose_pipeline.sh` 复用生产源码） | 真机实时摄像头未验证；模拟器 Vision 测试自动跳过 |
| 个人校准与异常状态机 | 已实现 | 自动化测试与模拟器演示 | 未进行长期真机使用验证 |
| 完整及局部人体评估 | 已实现 | 单元测试及真实视频素材（macOS Vision / Pexels 重验） | 受视角与人体遮挡影响 |
| 场景回放和合成骨架 | 已实现 | 模拟器验证 | 属于模拟数据，仅计入模拟统计 |
| ARKit 空间测量 | 已实现 | 测量计算测试及模拟空间演示 | 真实空间追踪与精度未验证 |
| SwiftData 历史记录 | 已实现 | 内存容器及模拟器验证 | 长期真机运行未验证 |
| Swift Charts 确定性统计 | 已实现 | 自动化测试及模拟器验证 | 无额外扩展计划 |
| 语音提醒 | 已实现 | 模拟器演示及逻辑测试 | 真机音频未验证 |
| Foundation Models 端侧模型 | 已实现 | 代码及可用性判断验证 | 真实端侧生成未验证；模拟器不可用 |
| OpenAI-compatible 云端模型 | 已实现 | URLProtocol 模拟网络测试、配置校验与 Keychain 测试 | 真实联网请求未验证 |
| App Intents 与 App Shortcuts | 已实现 | 编译、元数据及服务逻辑验证（10 Intent / 9 Shortcuts） | 真机系统调用未验证 |
| iOS 27.3 Siri AI Tool | 已实现 | SDK 编译及元数据验证（7 个 ToolIntent） | 真机自然语言调用未验证 |
| App Skill | 未实现 | 已有 SDK 调研记录 | 未发现公开注册接口，不宣称支持 |

---

## 5. 运行环境

- Xcode **27.3**（Build **27C47**）；iPhoneOS / iPhoneSimulator SDK 均为 **27.3**。
- 模拟器运行时：iOS **27.0**（24A434）；测试设备 `Posture iPhone 18 Pro`，UDID `140A531C-E952-41A6-89D3-76FBC6913A90`。
- 工程最低部署版本保持 **iOS 27.0**；Xcode 27.3 模拟器前台窗口为 `/Applications/Xcode.app/Contents/Applications/DeviceHub.app`（旧版独立 Simulator.app 不再使用）。
- XcodeGen：本环境现有可执行文件 `/tmp/xcodegen/xcodegen/bin/xcodegen`；若其他环境已将 `xcodegen` 加入 PATH，可直接使用 `xcodegen`。本轮未安装新软件。
- 真机 iPhone 15 Pro（iOS 27.3）未在本课程阶段联调；本轮未操作真机、未修改签名配置。
- 本项目不引入第三方 Swift 包、SDK、模型或音频资产。

---

## 6. 快速构建与运行

### 推荐运行方式（无需重新生成工程）

本项目已经提交完整 Xcode 工程文件。

1. 解压课程提交包。
2. 打开源码目录中的 Posture.xcodeproj。
3. 选择 Posture Scheme。
4. 选择本机可用的 iOS 27 模拟器。
5. 使用 Xcode 的 Run 功能完成构建与运行。

正式应用显示名称为 PosE，内部工程、Scheme 与构建产物仍使用 Posture。

建议使用 Xcode 27.3 或具备相应 SDK 接口的兼容版本，工程最低部署版本为 iOS 27.0。

普通课程运行及功能演示无需重新执行 XcodeGen，也无需安装 OpenSpec CLI。

XcodeGen 仅在需要重新生成工程时使用，OpenSpec CLI 仅用于规格管理与校验。

本项目的模拟器主要演示流程无需配置真实 API Key。

### 通用命令行构建示例

在源码根目录执行：

```bash
xcodebuild -project Posture.xcodeproj \
  -scheme Posture \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/PosEDerivedData \
  CODE_SIGNING_ALLOWED=NO build
```

该示例用于验证模拟器工程构建，不代表已经启动模拟器或完成真机安装。

### 开发环境专用命令

> 以下 XcodeGen 路径、项目目录及模拟器 UDID 为原开发环境示例。其他环境使用时应替换为本机实际路径和可用模拟器标识。

```bash
cd ~/codework/Posture

# 1. 重新生成工程（修改 project.yml 或增删源文件后；本环境使用现有 xcodegen）
/tmp/xcodegen/xcodegen/bin/xcodegen generate --spec project.yml --project .

# 2. 在模拟器构建 PosE（产物仍为 Posture.app，显示名由 Info.plist 的 CFBundleDisplayName=PosE 控制）
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,id=140A531C-E952-41A6-89D3-76FBC6913A90' \
  -derivedDataPath /tmp/PosEDerivedData build

# 3. 覆盖安装到模拟器（保留现有应用身份与数据容器；不要卸载 App 或抹除模拟器）
xcrun simctl install 140A531C-E952-41A6-89D3-76FBC6913A90 \
  /tmp/PosEDerivedData/Build/Products/Debug-iphonesimulator/Posture.app

# 4. 单元测试 / UI 测试（建议独立 DerivedData；先确保模拟器已启动）
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,id=140A531C-E952-41A6-89D3-76FBC6913A90' \
  -derivedDataPath /tmp/PosEDerivedData -only-testing:PostureTests test
xcodebuild -project Posture.xcodeproj -scheme Posture -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,id=140A531C-E952-41A6-89D3-76FBC6913A90' \
  -derivedDataPath /tmp/PosEDerivedData -only-testing:PostureUITests test

# 5. OpenSpec 严格校验
openspec validate --all --strict

# 6. macOS 宿主 Vision 算法验证（不依赖模拟器）
./Scripts/verify_pose_pipeline.sh

# 7. 场景回放关键点预处理（macOS Vision，复用生产 VideoPoseProcessor；输出仅含时间戳与关键点）
./Scripts/preprocess_replay_scene.sh <video.mp4> <output.pose.json> <sceneID> <title> <subtitle>
```

- 打开模拟器界面：`open "/Applications/Xcode.app/Contents/Applications/DeviceHub.app"`，或 `osascript -e 'tell application "DeviceHub" to activate'` 置前。
- 构建产物路径：`/tmp/PosEDerivedData/Build/Products/Debug-iphonesimulator/Posture.app`。
- 为保留现有监测记录、测量记录与设置，请**不要卸载 App、抹除模拟器或清理 App 容器**；更新时仅做正常覆盖安装。若系统图标缓存未刷新，不通过卸载或清空模拟器解决，详见交付说明。
- **真机构建（本轮未执行）**：只保留原有命令供后续真机验证参考，本轮未操作真机且未修改签名：
  ```bash
  xcodebuild -project Posture.xcodeproj -scheme Posture -destination 'platform=iOS,id=<UDID>' \
    -derivedDataPath /tmp/PosEDerivedData build
  xcrun devicectl device install app --device <UDID> \
    /tmp/PosEDerivedData/Build/Products/Debug-iphoneos/Posture.app
  ```

---

## 7. 推荐模拟器演示流程

以下演示均可在模拟器中完成，无需真实 API Key、无需真机；不预制虚假分析报告或伪造运行结果。

### 演示一：品牌及应用入口

- 在模拟器桌面展示 **PosE** 图标与名称，点击进入应用。
- 依次展示四个主要功能页面：监测、测量、分析、设置。
- 说明正式名称为 PosE（Posture & Position Evaluation），内部工程名为 Posture，工程与数据配置保持兼容。

### 演示二：局部人体坐姿评估

- 默认进入“监测 → 场景回放 → 办公桌笔记本”（真实办公视频 + 人体关键点叠加）。
- 展示头颈姿态判断（如“头颈姿态良好”）与躯干“未评估”。
- 展开“诊断”查看头前倾比等局部指标；完成“仅头颈”个人校准，确认显示“已校准 · 仅头颈”。

### 演示三：异常姿态判断

- 在场景菜单切换“瘫坐后仰”（或“长椅看手机”等既有场景）。
- 展示校准上下文隔离：切换场景后旧校准清除，需重新校准。
- 展示疑似异常 → 确认异常的状态变化与语音提醒（模拟器测试音频输出）。
- 结束监测并打开监测历史，展示来源标注、时长与异常片段记录。

### 演示四：环境测量

- 进入“测量”页，展示照片模拟空间提示：**真实办公照片 + 模拟测点，非真实 AR 测量**。
- 选择测量项目（如桌面高度），点选模拟三维测点，展示高度或水平距离计算。
- 保存测量记录，打开测量历史与详情，展示结果、模拟来源及仅详情保留的空间坐标。

### 演示五：智能分析

- 在“分析”页切换真实记录与模拟记录，展示两者分开统计且标注来源。
- 展示今日与近七日统计：有效监测时长、参考姿态占比、异常时长、确认异常次数。
- 展示 Swift Charts 趋势图与环境测量摘要。
- 展示本地/云端模型配置入口，并说明真实模型生成的验证边界（详见第 8 节）。

### 演示六：系统智能集成

- 在设置页展示 Siri 快捷指令示例：“用 PosE 开始监测坐姿”“用 PosE 查询坐姿状态”“用 PosE 设置坐姿提醒间隔”。
- 说明 App Intents、App Shortcuts 与 iOS 27.3 Siri AI Tool 实现；保留 10 个 Intent、9 个 Shortcuts、7 个 ToolIntent 的实际验证结果。
- 说明 App Skill 未实现、不宣称支持。

---

## 8. AI 模型配置说明

### 8.1 已实现能力

- 本地 Foundation Models 端侧模型路径：通过 `AnalysisReportProviding` 抽象与 `LocalFoundationModelProvider` 实现，并在界面提供可用性判断；模拟器不具备真实端侧生成条件。
- OpenAI-compatible 云端分析 provider：
  - 自定义 Base URL（OpenAI 兼容地址，自动补全 `/chat/completions`）；
  - 自定义模型名称；
  - API Key 输入；
  - Keychain 存储（Keychain 原地更新优先 `SecItemUpdate`，仅在不存在时创建）；
  - Chat Completions 请求构造与 Bearer 身份验证；
  - 结构化统计及测量数据上下文（不上传摄像头画面或关键点）；
  - 返回结果解析；
  - 清理空白后统一校验 3–5 条有效建议；
  - 网络失败及配置错误反馈；
  - 模型、来源、周期及记录变化时的异步请求隔离（旧请求结果/错误不覆盖当前状态）。

### 8.2 已实际验证部分

- 云端配置校验；
- `URLProtocol` 模拟网络请求与请求构造检查；
- 模拟响应解析与错误处理；
- Keychain 基础存储逻辑与更新优先逻辑；
- AI 报告异步竞态处理；
- 本地/云端统一的报告结构（总结、习惯分析、3–5 条有效建议）校验。

### 8.3 未验证部分

- 使用真实 API Key 请求第三方模型服务；
- 真实联网环境下的端到端报告生成；
- 不同服务商的实际接口兼容性；
- 真实服务的响应速度、额度及计费情况；
- Foundation Models 端侧真实生成（模拟器不可用，真机未验证）。

> **说明（本次课程验收边界）**：“云端 AI 分析已完成 OpenAI 兼容接口的客户端实现，并通过模拟网络请求验证。由于本次课程验收未使用有效第三方 API 配置，尚未进行真实云端模型的端到端报告生成测试。”

### 8.4 真实使用时配置路径（以实际界面为准）

1. 打开 App 底部 **设置**。
2. 在 **AI 分析模型** 区域，将 **模型来源** 从“本地模型”切换为“云端模型”。
3. 填写三项配置：
   - **Base URL**（如 `https://api.deepseek.com/v1`，自动补全 `/chat/completions`）；
   - **模型名称**（如 `deepseek-chat`）；
   - **API Key**。
4. 当前界面**没有单独的“保存”按钮**：配置字段通过界面绑定直接生效，应用会尝试将 API Key 保存到本机 Keychain。当前界面的“已保存到钥匙串”提示依据配置字段状态显示，尚未完整反映底层写入失败情况，因此不能单独作为 Keychain 写入成功或第三方 API 联调成功的证据。若配置不完整或格式无效，界面显示橙色校验提示。
5. 前往底部 **分析** 页，在存在对应来源（真实或模拟）的统计或测量数据时，点击生成分析报告入口请求报告；未配置或配置无效时生成入口给出阻塞/错误提示。

- 本仓库与文档不保存任何真实 API Key；本轮未索取、读取、上传或使用真实 API Key，也未发起真实云端请求。
- S6 状态说明：S6 已完成 Keychain 原地更新及底层操作结果检查，设置页尚未完整反馈底层写入失败，作为已知非阻塞限制保留；本轮不修改相关业务逻辑，也不扩大验证范围或把配置字段显示当作联调成功证据。

---

## 9. 测试与验证结果

### 9.1 本轮品牌与交付验证（2026-12-20，实际执行）

| 验证项 | 实际结果 |
| --- | --- |
| XcodeGen 工程一致性 | 使用现有 XcodeGen 从 `project.yml` 重新生成工程成功；`Posture.xcodeproj`、`Posture/Info.plist` 与配置一致 |
| 模拟器 App 构建 | `xcodebuild ... build` 成功（`** BUILD SUCCEEDED **`），无本轮新增构建错误 |
| 测试目标编译 | `PostureTests` 与 `PostureUITests` 测试目标编译构建通过 |
| 最低部署版本 | 构建产物 `MinimumOSVersion = 27.0`；`project.yml` deploymentTarget 保持 27.0 |
| 工程身份 | Scheme 仍为 `Posture`；`PRODUCT_NAME = Posture`；`CFBundleName = Posture`；`CFBundleIdentifier = com.metahumanz.Posture` |
| 显示名称 | 构建产物 `CFBundleDisplayName = PosE`；`Posture/Info.plist` 与 `project.yml` 同步为 PosE |
| App Icon | `AppIcon-1024.png`（1024×1024，无 alpha）已接入 Asset Catalog；构建产物含 `CFBundleIconName = AppIcon`、`AppIcon60x60@2x.png`（120×120）与 `AppIcon76x76@2x~ipad.png`（152×152），编译图标 alpha 全为 255 |
| 桌面与品牌文案 | 模拟器覆盖安装后桌面显示 PosE 图标与名称；设置页 Siri 示例与 IntentDescription 使用 PosE；内部 Posture 标识保留 |
| App Intents 元数据 | 直接解析构建产物 `Metadata.appintents/extract.actionsdata`：`actions` 10 个、`autoShortcuts` 9 个、含 `com.apple.link.systemProtocol.ToolIntent` 的 action 7 个；iOS 27.3 `ToolIntent` 扩展的 `@available(iOS 27.3, *)` 声明未改变 |
| 单元测试 | **99 tests / 18 suites：97 passed、2 skipped、0 failed**；2 项跳过为既有模拟器自动跳过的 Vision 测试（模拟器无 Vision 姿态计算设备） |
| 四 Tab 基础回归 | 本轮临时隔离 UI 冒烟测试 **1 passed**：启动应用，四 Tab 存在，监测/测量/分析/设置页面与测量项目、姿态统计、环境摘要入口正常；临时测试文件未纳入仓库 |
| OpenSpec 严格校验 | `openspec validate --all --strict`：5 passed、0 failed（4 个 spec + 1 个 phase-0 change 信息项） |
| 品牌截图 | 在 `docs/final/screenshots/` 整理 10 张代表性截图（新截取桌面、分析、设置；复用一致历史界面并注明来源） |

### 9.2 功能冻结基线历史证据（`ce56a39`，本轮未重跑）

- Codex 最终独立复核确认 M1–M5 全部通过、48 项独立隔离回归测试通过、App/单元/UI 测试目标构建通过、OpenSpec 严格校验通过、最低部署版本 iOS 27.0 正确、10 个 App Intent / 9 个 App Shortcuts / 7 个 ToolIntent 元数据正确，无阻塞性新增回归。
- 既有 UI 测试（历史基线记录）：**2 passed**，覆盖照片模拟空间完整测量流程与分析页来源/周期/设置页文案风格；本轮为保持模拟器现有设置与历史数据，未重跑会修改设置/写入测量记录的既有 UI 测试。
- macOS Vision 实际算法验证（宿主编译并运行生产 Vision 适配层与分类器）：
  - `standard_012.jpg`：joints=19，trunk=11.059，head=0.108，class=standard；
  - `forwardhead_010.jpg`：joints=19，trunk=18.093，head=0.216，class=forwardHead；
  - `posture_demo.mp4`：40 帧，classCounts 为 standard 20 / forwardHead 20；校准后分类保持正确。
- Phase 5B.2 Pexels 真实视频重验（`docs/phase-5b.2/验证报告.md`）：
  - `#5271737`（默认场景 `office_desk`，97 帧 JSON）：290/290 帧 `headOnly`，未校准与仅头颈校准后均为 `standard/headOnly`，起始 20 帧完成头颈校准（`baselineHead=0.132`、`baselineTrunk=nil`），全程无确认/恢复事件；
  - `#9883925`（背侧办公，未打包）：坐姿段 1632 帧可局部评估头颈，坐定后 20 帧完成仅头颈校准（`baselineHead=0.116`），全程无确认事件；背侧视角不适合判断前后前倾，仅记录边界。
- 上述证据属于历史验证记录；本轮品牌更新未改动算法、状态机、校准、数据模型或业务逻辑。

---

## 10. 已知限制

- 真机摄像头 + Vision 实时姿态识别与性能未验证；模拟器无真实摄像头画面，模拟器自动跳过 2 项 Vision 测试。
- ARKit 真实空间追踪、测点锚定与测量精度未验证；模拟器展示为“真实办公照片 + 模拟测点”的照片模拟空间，不宣称真实 AR 测量。
- Foundation Models 端侧真实生成未验证（模拟器不可用）；真实云端模型端到端生成未验证（未提供有效 API 配置，未发起真实请求）。
- 真机 Siri AI Tool 自然语言调用、App Shortcuts 系统集成、真机音频播报、权限完整流程、长期运行与持久化兼容性未验证。
- 场景回放与合成骨架属于模拟数据，仅计入模拟统计，不代表真实使用数据。
- 完整/局部人体评估受拍摄视角与人体遮挡影响；默认办公场景髋部被桌面遮挡，仅评估头颈，躯干显示“未评估”。
- 当前 SDK 未发现公开 App Skill 注册接口，App Skill 未实现且不宣称支持。
- 本轮未读取、写入或删除模拟器 TCC 权限数据库，未重置权限、未卸载 App、未抹除模拟器或删除历史记录；模拟器相机权限处理经过见内部开发记录 `docs/final/开发记录-模拟器相机权限.md`。

---

## 11. 开源项目及素材声明

- 本项目未引入第三方 Swift 包、第三方 SDK、第三方模型或音频资产；未复用开源项目的业务代码与模型。本项目自身不因使用下列第三方素材而改变自身许可证选择。

### PoseMon（Apache License 2.0）

- 来源：`https://github.com/linyiLYi/pose-monitor`，Copyright (c) Lin Yi。
- 适用素材：
  - `Posture/Resources/Assets.xcassets/OfficeScenePhoto.imageset/office_photo.jpg`：PoseMon 标准坐姿真实照片 `standard_012.jpg`，作为“照片模拟空间”背景；其上三维测点为模拟生成，非真实 AR 测量。
  - `PostureTests/Fixtures/standard_012.jpg`、`forwardhead_010.jpg`（等比缩小至最长边 1024px）及由其合成的 `posture_demo.mp4`，仅作离线真实图片/视频算法测试。
- **Apache License 2.0 完整许可证全文随附**：
  - `PostureTests/Fixtures/PoseMon-LICENSE-Apache-2.0.txt`
  - `Posture/Resources/Scenes/PoseMon-LICENSE-Apache-2.0.txt`
- 适用范围与再分发声明：`PostureTests/Fixtures/NOTICE.txt`、`Posture/Resources/Scenes/CREDITS.txt`；再分发上述照片或测试素材时，请随附对应 NOTICE/CREDITS 与完整 Apache License 2.0 文本。

### Mixkit（Mixkit Stock Video Free License）

- 许可：`https://mixkit.co/license/`
- `bench_phone.mp4`：素材 #4899（`https://assets.mixkit.co/videos/4899/4899-720.mp4`），取前 12.6 秒，裁剪为 9:16 720×1280，移除音轨，H.264 重编码。
- `slouch_recline.mp4`：素材 #49537（`https://assets.mixkit.co/videos/49537/49537-720.mp4`），截取 3.5s–14.5s，1280×720，移除音轨，H.264 重编码。

### Pexels（Pexels License）

- 许可：`https://www.pexels.com/license/`
- `office_desk.mp4`：素材 #5271737（`https://www.pexels.com/video/5271737/`），保持 1920×1080、11.64s 原画面，未裁剪未拼接，作为默认“办公桌笔记本”场景。
- Pexels #9883925 仅作算法验证，未打包进应用。

### 场景关键点 JSON

- `office_desk.pose.json`、`bench_phone.pose.json`、`slouch_recline.pose.json` 由 `Scripts/preprocess_replay_scene.swift` 在 macOS 上调用项目生产 Vision 代码生成，仅包含真实帧时间戳与人体关键点坐标/置信度，不包含姿态分类、状态机状态或提醒标签。

### App Icon

- `Posture/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` 为本项目本轮原创正式图标：使用 CoreGraphics 程序化绘制（生成脚本 `Scripts/make_app_icon.swift`），未使用第三方图标素材或商业应用图标，不虚构第三方作者或授权。
- 设计说明与规格见 `docs/final/AppIcon-设计说明.md`；素材来源汇总见 `Posture/Resources/Scenes/CREDITS.txt` 与 `PostureTests/Fixtures/NOTICE.txt`。

---

## 12. 工程结构与详细文档索引

### 12.1 主要工程结构

```text
Posture.xcodeproj/                 内部工程文件（由 XcodeGen 从 project.yml 生成）
project.yml                        XcodeGen 配置；CFBundleDisplayName = PosE；PRODUCT_NAME = Posture
Posture/
  App/                             App 入口与 RootView 四 Tab
  Core/                            Keychain、AppSettings、持久化、语音、路由
  Domain/                          姿态分类、校准、状态机、统计、AI 上下文与模型
  Features/
    PostureMonitor/                监测页、摄像头/回放/合成骨架、骨架叠加
    EnvironmentMeasure/            ARKit 与照片模拟空间、测量历史
    AIAnalysis/                    智能分析、Swift Charts、AI 报告
    Settings/                      设置页（提醒、模型配置、校准、Siri 示例）
    Siri/                          App Intents、App Shortcuts、ToolIntent、查询服务
  Resources/
    Assets.xcassets/               AppIcon（AppIcon-1024.png）、OfficeScenePhoto、AccentColor
    Scenes/                        场景视频、关键点 JSON、CREDITS.txt、PoseMon LICENSE
  Info.plist                       CFBundleDisplayName = PosE
PostureTests/                      单元测试与夹具（PoseMon 许可文本、NOTICE.txt）
PostureUITests/                    模拟器 UI 测试
Scripts/                           Vision 验证、场景预处理、App Icon 生成脚本
openspec/                          specs、project.md、归档变更
docs/                              阶段报告与最终交付文档
```

### 12.2 最终交付文档

- **最终交付说明**：`docs/final/最终交付说明.md`（课程技术要求对应、演示流程、功能矩阵、云端模型专项、验证结果、许可、截图来源、交付状态）
- **App Icon 设计说明**：`docs/final/AppIcon-设计说明.md`
- **最终品牌截图**：`docs/final/screenshots/`（见下表）
- 内部开发记录：`docs/final/开发记录-模拟器相机权限.md`（仅内部留存，不计入最终交付说明正文）
- 产品基线、架构、决策与调研：`openspec/project.md`
- 需求基线：`openspec/specs/`（posture-monitoring / environment-measurement / feedback-insights / siri-integration）
- OpenSpec 归档：`openspec/changes/archive/`（phase-1 至 phase-5b2）

### 12.3 最终品牌截图（`docs/final/screenshots/`）

| 文件 | 内容 | 来源 |
| --- | --- | --- |
| `01-home-pose-icon.png` | PosE 桌面图标与显示名称 | 本轮 2026-12-20 模拟器实拍（覆盖安装后） |
| `02-office-partial-uncalibrated.png` | 默认办公场景局部人体评估（未校准） | 复用 `docs/phase-5b.2/screenshots/01-office-partial-uncalibrated.png`（界面主体与当前一致，无旧品牌名） |
| `03-office-partial-calibrated.png` | 仅头颈校准完成状态 | 复用 `docs/phase-5b.2/screenshots/04-office-partial-calibrated.png`（界面主体与当前一致，无旧品牌名） |
| `04-replay-slouch-confirmed.png` | “瘫坐后仰”确认异常与语音提醒状态 | 复用 `docs/phase-5b/screenshots/03-replay-slouch-confirmed.png`（界面主体与当前一致，无旧品牌名） |
| `05-monitoring-history.png` | 监测历史与来源标注 | 复用 `docs/phase-5b/screenshots/09-monitoring-history.png`（界面主体与当前一致，无旧品牌名） |
| `06-photo-space-measure.png` | 照片模拟空间测量结果 | 复用 `docs/phase-5b/screenshots/06-photo-space-measure-result.png`（界面主体与当前一致，无旧品牌名） |
| `07-measure-history-detail.png` | 测量历史详情 | 复用 Phase 5A 历史截图 `docs/phase-5a/screenshots/13-measure-history-detail.png`，测量详情布局与主要信息保持一致。当前版本已将来源文案由“模拟空间数据源（模拟点）”更新为“照片模拟空间（模拟测点）”，以实际运行界面为准。 |
| `08-analysis-simulated-today.png` | 智能分析模拟记录今日统计与 Swift Charts | 本轮 2026-12-20 模拟器实拍 |
| `09-analysis-simulated-7days.png` | 智能分析模拟记录近七日统计 | 本轮 2026-12-20 模拟器实拍 |
| `10-settings-siri-pose.png` | 设置页与 Siri 快捷指令 PosE 文案 | 本轮 2026-12-20 模拟器实拍 |

> 截图来源说明：本轮新截图来自覆盖安装后的模拟器实拍；复用截图来自对应阶段验收记录，主要布局与信息与当前界面基本一致且不包含旧品牌名。其中第 07 张存在上述来源文案差异，其余页面以实际运行界面为准。

### 12.4 历史阶段报告与截图

- **Phase 0**：`openspec/changes/phase-0-foundation/`
- **Phase 5A 体验优化**：`docs/phase-5a/体验评估报告.md`、`docs/phase-5a/screenshots/`
- **Phase 5B 场景回放与模拟空间**：`docs/phase-5b/场景回放与模拟空间体验说明.md`、`docs/phase-5b/screenshots/`
- **Phase 5B.1 素材检查与校准隔离**：`docs/phase-5b.1/素材检查报告.md`、`docs/phase-5b.1/screenshots/`
- **Phase 5B.2 部分人体可见性适配**：`docs/phase-5b.2/验证报告.md`、`docs/phase-5b.2/screenshots/`
- **最终交付与品牌更新**：`docs/final/最终交付说明.md`、`docs/final/AppIcon-设计说明.md`、`docs/final/screenshots/`

---

## 13. 开发阶段与历史基线

> 以下为历史开发记录的真实摘要，不替代各阶段详细报告。功能冻结基线为 `ce56a39`（`fix: resolve final review findings`）；本轮仅进行最终品牌更新、图标接入、交付文档整理与必要验证，不新增业务阶段。

- **Phase 0**：完成工程骨架与四项技术验证规划（真机验证后置）；OpenSpec 需求基线建立。
- **Phase 1**：完成模拟器优先姿态监测业务：输入源抽象、个人校准、姿态分类、持续时间状态机、TTS 语音提醒、SwiftData 监测会话。
- **Phase 2**：完成 AR 工作环境测量：5 类手动测量项目、真实 ARKit 与明确标识的模拟空间数据源共享计算与会话逻辑、SwiftData 测量记录与历史页、侧面拍摄引导与实际监测时长统计。
- **Phase 3**：完成智能分析与个性化反馈：今日/近七日确定性统计、真实与模拟记录分开统计、Swift Charts、环境摘要与数值趋势、结构化上下文、本地 Foundation Models 报告、OpenAI 兼容云端模型配置与 Keychain 保存、四种提醒文案风格。
- **Phase 4**：完成 Siri 深度集成：开始/结束监测页面衔接、姿态/测量/综合摘要查询、提醒设置、9 项 App Shortcuts；补齐 iOS 27.3 `ToolIntent` 暴露与编译验证。
- **Phase 5A**：完成产品体验优化（不新增功能与四 Tab 结构）：监测页紧凑状态条、折叠诊断、底部控制区、保存反馈、颈部峰值改存头前倾比、历史精简、测量项目两行自适应、分析页模型菜单与底部安全区等。
- **Phase 5B**：完成场景回放与模拟器产品验收：内置 Mixkit/Pexels 真实连续动作坐姿场景关键点 JSON，完全复用正式校准、分类、状态机、语音与记录逻辑；照片模拟空间改用真实办公照片 + 模拟测点；保留合成骨架作为可重复自动化测试数据源；真实/模拟来源隔离与标注。
- **Phase 5B.1**：完成 Pexels 素材检查与同场景校准隔离；实测 #9883925 与 #5271737 最初无法通过正式分类器/校准，按“不调阈值、不伪造、不拼接”原则记录；补齐回放校准上下文隔离（同场景保留，切换场景/输入源清除）。
- **Phase 5B.2**：完成办公场景部分人体可见性适配：头颈/躯干可用性解耦、髋部遮挡时肩宽通用尺度估算、仅头颈校准与“未评估”显示、完整人体原公式/阈值与时间去抖保持；Pexels #5271737 接入默认场景“办公桌笔记本”，#9883925 仅记录背侧边界。
- **最终收尾**：修复校准结束瞬间短暂“未检测到人体”；核对 Xcode 27.3 / SDK 27.3 / 模拟器 iOS 27.0；接入 7 个 `ToolIntent`；完成最终构建、回归测试与交付文档。
- **独立审查缺陷修复（`ce56a39`）**：M1–M5 已全部修复并通过验证，建议项已完成主要处理。S6 已完成 Keychain 原地更新及底层操作结果检查，设置页尚未完整反馈底层写入失败，作为已知非阻塞限制保留。具体包括摄像头无人帧与检测异常区分、AI 报告异步版本隔离、校准连续样本/暂停计时/异常收尾、监测会话保存结果反馈、异常收尾与恢复语音区分、确认异常次数文案、快照来源标记、统一 3–5 条建议校验、Keychain 原地更新、统一头点几何校验、完整 PoseMon Apache 2.0 许可证与路径修正；48 项独立隔离回归测试通过，功能正式冻结。
- **最终品牌与交付（本轮）**：`CFBundleDisplayName = PosE` 与 `project.yml`/`Info.plist` 同步；更新设置页 Siri 示例与 IntentDescription 的用户可见 PosE 品牌；接入本轮原创 1024×1024 无 alpha 正式 App Icon；更新 README、最终交付说明、App Icon 设计说明与最终品牌截图；完成构建、测试目标、元数据、OpenSpec 严格校验与基础回归验证；内部工程名 `Posture`、Bundle Identifier、签名与数据容器相关配置保持不变。

完整逐阶段技术决策与历史验证输出保留在 `openspec/project.md` 及 `docs/phase-*` 各阶段报告中，未删除任何历史开发记录。
