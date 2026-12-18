# Tasks

## 1. 环境与依赖
- [x] 1.1 检查 Xcode 27.2 / Swift 6.4.2 / iOS 27.2 SDK / iOS 27.0 模拟器运行时
- [x] 1.2 安装 OpenSpec 2.4.1 并初始化 `openspec/`
- [x] 1.3 下载 XcodeGen 2.49.1 用于生成工程
- [x] 1.4 检查 iPhone 15 Pro 连接状态（当前 unavailable，待用户连接）

## 2. 调研
- [x] 2.1 调研 PoseMon：MoveNet、51 维 MLP 分类、30/60 帧状态机、预置音频、Apache 2.0 边界
- [x] 2.2 查阅 Apple 文档：Vision `DetectHumanBodyPoseRequest`、ARKit raycast、Foundation Models、App Intents `ToolIntent`
- [x] 2.3 确认 `ToolIntent` / `@AppIntent(.tool)` 仅 iOS 27.3+（SDK 27.3），本机 SDK 27.2 不含

## 3. 基线文档
- [x] 3.1 `openspec/project.md`：产品基线、架构、分阶段计划、决策、PoseMon 结论
- [x] 3.2 `openspec/specs/`：4 个能力域需求基线
- [x] 3.3 `openspec/changes/phase-0-foundation/`：proposal / design / tasks

## 4. 工程与验证
- [x] 4.1 创建 `project.yml`、源码、资源、测试，生成 `Posture.xcodeproj`
- [x] 4.2 模拟器构建通过（Swift 6 严格并发，零警告）
- [x] 4.3 `PostureAnalyzer` 4 项单元测试通过
- [x] 4.4 模拟器启动冒烟测试（Tab 栏、摄像头权限弹窗、监测状态面板）
- [ ] 4.5 待验证（真机后置验收）：实时摄像头 + Vision 关键点与骨架叠加
- [ ] 4.6 待验证（真机后置验收）：ARKit 空间追踪与两点距离测量
- [ ] 4.7 待验证（真机后置验收）：Foundation Models 端侧生成
- [ ] 4.8 待验证（真机后置验收）：iOS 27.3 Siri AI Tool 调用（需更新 Xcode 27.3）

> 2026-12-19 调整：真机验证不再是后续开发前置条件；Phase 1 起采用模拟器优先、真机补充验收。
