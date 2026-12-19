# Tasks

## 1. 场景素材与 macOS Vision 预处理
- [x] 1.1 选取两段真实连续动作视频（Mixkit #4899 长椅看手机、#49537 瘫坐后仰）并记录来源/许可（`CREDITS.txt`）
- [x] 1.2 编写 `Scripts/preprocess_replay_scene.{swift,sh}`，复用生产 `VideoPoseProcessor` / Vision 生成仅含时间戳与关键点的 JSON（过滤低置信/缺肩髋头帧、约 10 fps、无分类标签）
- [x] 1.3 生成 `bench_phone.pose.json`（101 帧 / 12.6s）与 `slouch_recline.pose.json`（76 帧 / 11s）并验证正式状态机事件
- [x] 1.4 选取真实办公照片 PoseMon `standard_012.jpg` 放入资产目录并记录许可

## 2. 坐姿场景回放
- [x] 2.1 `ReplayScene` 模型与内置场景目录；时间序列解码为 `PoseFrame`（`.sceneReplay`）
- [x] 2.2 `ReplayPoseFrameSource`：AVPlayer 静音播放、30Hz 时间观察者、按媒体时间戳发射帧、单调会话时间戳、循环清空/重启
- [x] 2.3 `ReplayVideoView`（AVPlayerLayer resizeAspect）与 `PoseOverlayView` fit 映射对齐；保留合成骨架 fill + 偏移
- [x] 2.4 `PoseMonitorViewModel` 集成场景回放输入、场景切换、播放器发布与错误处理；模拟器默认场景回放、真机默认摄像头
- [x] 2.5 `PostureMonitorScreen` 视频背景与顶部遮罩、单处“场景回放 · 演示视频”徽标、场景菜单/校准/进度/说明，保留诊断与保存反馈
- [x] 2.6 保留合成骨架 `.demo` 数据源与自动循环，界面命名与徽标更新

## 3. 照片模拟空间
- [x] 3.1 `SimulatedSpacePoint` 增加照片归一化锚点，保持三维位置与测量值不变
- [x] 3.2 `SimulatedSpaceView` 改为真实照片背景 + 锚点定位，保留点选、选中高亮、连线与 `space-point-*` 标识
- [x] 3.3 来源标识更新为“真实办公照片 + 模拟测点 · 非真实 AR 测量”，历史/来源显示“照片模拟空间”，模拟器仍默认模拟空间

## 4. 来源标注与统计隔离
- [x] 4.1 `PoseSourceKind.sceneReplay` 与 `isSimulated`；`RecordOrigin` 映射 `.sceneReplay/.demo → .simulated`、摄像头真实、视频/图片排除
- [x] 4.2 监测历史来源橙色标注；分析页空状态/声明、Siri 模拟副标题与记录适配说明同步
- [x] 4.3 单元测试覆盖来源映射与报告声明

## 5. 验证、文档与体验交付
- [x] 5.1 新增 `ReplaySceneTests` 与照片锚点测试；单元测试 68 tests / 16 suites 全量通过
- [x] 5.2 既有 UI 测试（MeasurementFlowUITests、AnalysisScreenUITests）全量通过
- [x] 5.3 模拟器实际体验验证：长椅标准/校准、菜单切换瘫坐后仰确认异常、监测历史、合成骨架切换、照片模拟空间测量/历史、分析模拟统计（截图记录）
- [x] 5.4 更新 `docs/phase-5b/`、README、`openspec/project.md`、归档 OpenSpec 变更并提交 Git
- [ ] 5.5 启动模拟器保持应用运行，等待用户亲自体验并反馈；确认后再决定是否进入真机联调（真机联调暂缓）
