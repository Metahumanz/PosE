# Posture（Phase 0）

原生 iOS 个人坐姿及工作环境管理应用。当前为 Phase 0：工程骨架 + 四项技术验证（摄像头 + Vision、ARKit 测距、Foundation Models、Siri App Intent）。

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
```

## 文档

- 产品基线、架构、分阶段计划与调研结论：`openspec/project.md`
- 需求基线：`openspec/specs/`（posture-monitoring / environment-measurement / feedback-insights / siri-integration）
- Phase 0 变更：`openspec/changes/phase-0-foundation/`
- PoseMon（Apache 2.0）仅作设计参考，未复用其代码、模型与音频资产。
