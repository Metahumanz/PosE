# PosE App Icon 设计说明

- 日期：2026-12-20
- 产品名称：PosE — Posture & Position Evaluation

## 1. 素材来源

本轮未收到外部提供的最终图标文件，因此按照项目品牌方向制作了原创正式图标。图标由本项目使用 CoreGraphics 程序化绘制，生成脚本保留在 `Scripts/make_app_icon.swift`；未使用第三方图标包、图片素材、商业应用图标或外部图片生成服务，不涉及第三方版权与授权。

## 2. 设计说明

- 背景：青绿到深青的克制渐变（`#0BA7A6` → `#0C7F95` → `#075A78`），叠加上方柔和青绿色径向高光，延续项目的青色、蓝绿色与健康科技气质。
- 主体：白色抽象坐姿轮廓，由头部圆形、轻微 S 形脊柱曲线、大腿与小腿四部分组成，使用粗圆角线条，保证缩小到桌面尺寸后仍可辨认。
- 空间与测量元素：上方半透明空间参考圆弧表达平衡与评估；左侧竖向参考线与底部水平基线、端点短刻度以少量线条表达空间测量，避免过多装饰与数字。
- 智能评估点：躯干中部的浅薄荷色小圆点作为视觉焦点，表达姿态评估与智能反馈。
- 不使用文字、完整英文名称、写实人体、应用截图或大量关键点。

## 3. 资源规格与接入

| 项目 | 内容 |
| --- | --- |
| 正式资源 | `Posture/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` |
| Asset Catalog 配置 | `Posture/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`（universal / ios / 1024×1024 / `"filename": "AppIcon-1024.png"`） |
| 尺寸与格式 | 1024×1024 PNG，完整方形画布，不预先裁剪系统圆角 |
| 透明通道 | 源文件无透明通道（`hasAlpha: no`）；构建产物 `AppIcon60x60@2x.png`（120×120）与 `AppIcon76x76@2x~ipad.png`（152×152）实测 alpha 最小/最大值均为 255 |
| 工程配置 | `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` 保持不变 |
| 构建产物 | 构建后 `Posture.app/Info.plist` 含 `CFBundleIconName = AppIcon`，并包含上述编译图标文件 |

## 4. 重新生成

```bash
xcrun swift Scripts/make_app_icon.swift
# 输出 /tmp/AppIcon-1024.png（1024×1024，无 alpha），再复制到
# Posture/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
```

未提供单独的深色或着色图标；按本轮范围不额外扩展深色/着色图标。
