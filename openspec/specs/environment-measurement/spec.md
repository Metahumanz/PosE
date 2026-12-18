# environment-measurement Specification

## Purpose
使用 ARKit 空间追踪测量桌面、座椅、显示器等物体的高度和相对距离，并给出清晰可复现的测量结果。

## Requirements
### Requirement: AR 空间追踪
在支持 ARKit 世界的设备上，系统 SHALL 启动世界追踪并实时展示追踪状态；追踪受限时 MUST 提示原因（初始化中、移动过快、特征不足、恢复中）。

#### Scenario: 真机启动测量页
- **WHEN** 用户在支持 ARKit 的真机上打开测量页
- **THEN** 系统启动摄像头与世界追踪，并显示“空间追踪正常”

#### Scenario: 设备不支持 ARKit
- **WHEN** 运行环境不支持 ARKit（如模拟器）
- **THEN** 系统显示不支持说明且不崩溃

### Requirement: 两点距离测量
用户 SHALL 能在识别到的表面选取两个点，系统 MUST 计算并显示两点间的三维直线距离（单位厘米），并 MUST 保留最近一次测量结果。

#### Scenario: 测量桌面两点距离
- **WHEN** 用户在追踪正常时依次点击两个表面点
- **THEN** 系统在两点处显示标记与连线，并显示两点距离（厘米）

#### Scenario: 未命中平面
- **WHEN** 用户点击的位置未命中任何表面
- **THEN** 系统提示“未命中平面”并允许重试，不产生测量点

### Requirement: 重测与重置
用户 SHALL 能清除当前测量点并重新开始；完成一次测量后再次点击表面 MUST 从新的起点重新测量。

#### Scenario: 重新测量
- **WHEN** 用户点击“重新测量”
- **THEN** 系统清除标记、连线与当前距离显示
