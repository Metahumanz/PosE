# Proposal

## Why

Phase 0 需要用最小成本验证四个高风险技术点（实时摄像头 + Vision、ARKit 空间测距、Foundation Models 端侧调用、iOS 27.3 Siri AI Tool），并建立可继续演进的原生工程骨架与需求基线。

## What Changes

- 新建原生 SwiftUI 工程 `Posture`（XcodeGen 管理，Swift 6，iOS 27.0+），初始化 Git。
- 建立 4 个能力域的需求基线（见 `openspec/specs/`）与精简项目基线（`openspec/project.md`）。
- 在正式工程中实现四个可运行技术验证：
  - 监测页：前置摄像头 + Vision 人体关键点 + 骨架叠加 + 基础躯干角判定。
  - 测量页：ARKit 世界追踪 + 平面 raycast 两点距离（厘米）。
  - 分析页：Foundation Models 端侧模型可用性检查与文本建议生成。
  - Siri：3 个 App Intent + AppShortcutsProvider；iOS 27.3 起标注 `.tool` 暴露为 Siri AI Tool。
- 添加 `PostureAnalyzer` 单元测试。

## Capabilities

### New Capabilities

无（目标能力基线已写入 `openspec/specs/`；本变更为工程与技术验证，不新增用户可见行为）。

### Modified Capabilities

无。

## Impact

- 新增 `project.yml`、`Posture.xcodeproj`、`Posture/` 源码、`PostureTests/`、`openspec/`。
- 依赖系统框架：SwiftUI、Observation、AVFoundation、Vision、ARKit、RealityKit、FoundationModels、AppIntents。
- 真机验证依赖 Xcode 27.3（SDK 27.3，Siri AI Tools）与已连接的 iPhone 15 Pro。
