# Design

## Context

工程从零开始，目标真机为 iPhone 15 Pro（iOS 27.3，已启用新版 Siri AI）。本机当前为 Xcode 27.2 + iOS 27.2 SDK；`ToolIntent` / `@AppIntent(.tool)` 仅在 SDK 27.3 提供，Siri AI 验证需 Xcode 更新到 27.3。

## Goals / Non-Goals

**Goals:**
- 四个技术验证以正式模块形式落地，后续 Phase 可直接扩展。
- 模拟器可构建、可跑单元测试；真机可完成四项验证。

**Non-Goals:**
- 不做个人校准、去抖状态机、TTS 提醒、SwiftData 历史统计（Phase 1–3）。
- 不做云端模型接入（仅保留抽象与开关位）。
- 不引入第三方库。

## Decisions

- **Vision 新 API**：使用 `DetectHumanBodyPoseRequest`（iOS 18+），`perform(on:orientation: .up)`；相机输出连接固定竖屏角度 90°，避免 Vision 方向推断。
- **坐标映射**：前置预览镜像、数据输出不镜像；`PoseOverlayView` 按 `1 - x` 翻转并做 `resizeAspectFill` 对齐。
- **姿态判定（Phase 0 临时）**：肩中点—髋中点连线与竖直方向夹角 ≥ 20° 判为“躯干倾斜”，单位换算使用画面宽高比；缺失四点半身点时为“检测中”。
- **AR 测距**：`ARView(cameraMode: .ar, automaticallyConfigureSession: false)` 手动运行 `ARWorldTrackingConfiguration`（水平+垂直），`raycast(allowing: .estimatedPlane, alignment: .any)`；两次命中点用 `simd_distance` 求距离，用球体与圆柱可视化。
- **端侧 AI**：`SystemLanguageModel.default.availability` 驱动 UI 状态；`LanguageModelSession` 每次生成独立会话，输入仅为本机汇总文本。
- **Siri**：Phase 0 使用 `AppIntent` + `AppShortcutsProvider`；核心 Intent 已填充 title/description/参数说明，待 SDK 27.3 补 `@AppIntent(.tool)`。
- **跨视图/Intent 数据**：`SharedDefaults`（UserDefaults.standard）存最近姿态、最近测距、提醒间隔；Phase 0 足够，拆 Extension 时迁移 App Group。

## Risks / Trade-offs

- Xcode 27.2 无法编译 `@AppIntent(.tool)`：Siri AI Tool 真机验证阻塞在 Xcode 27.3 更新。
- 模拟器无摄像头与 ARKit：两项验证需 iPhone 真机；模拟器仅验证构建、UI 壳与单元测试。
- 模拟器通常无 Apple Intelligence：Foundation Models 在真机验证生成，模拟器最多验证可用性状态展示。
- Phase 0 的启发式姿态判定阈值不是最终产品算法，Phase 1 通过个人校准与去抖状态机替换。
- 前置摄像头 2D 关键点无法可靠识别“翘二郎腿”，需后续侧面/后置或规则补充。
