import AVFoundation
import Observation
import QuartzCore
import SwiftData

@MainActor
@Observable
final class PoseMonitorViewModel {
    enum MonitorInput: String, CaseIterable, Identifiable {
        case sceneReplay
        case demo
        case camera

        var id: String { rawValue }

        var title: String {
            switch self {
            case .sceneReplay: "场景回放"
            case .demo: "合成骨架"
            case .camera: "摄像头"
            }
        }
    }

    static var defaultInput: MonitorInput {
        #if targetEnvironment(simulator)
        .sceneReplay
        #else
        .camera
        #endif
    }

    private(set) var input: MonitorInput = PoseMonitorViewModel.defaultInput

    private(set) var replayScene: ReplayScene = ReplaySceneCatalog.defaultScene

    /// 场景回放视频播放器（仅场景回放输入时非 nil），由 UI 的视频层同步展示。
    private(set) var replayPlayer: AVPlayer?

    var demoScenario: DemoScenario = .auto {
        didSet {
            (source as? DemoPoseFrameSource)?.scenario = demoScenario
        }
    }

    private(set) var authorizationStatus: AVAuthorizationStatus
    private(set) var cameraSession: AVCaptureSession?
    private(set) var currentFrame: PoseFrame?
    private(set) var state: PostureMonitorState = .noPerson
    private(set) var metrics: PostureMetrics = .empty
    private(set) var isRunning = false
    private(set) var isCalibrating = false
    private(set) var calibrationProgress = CalibrationProgress(
        collectedFrames: 0,
        requiredFrames: 20,
        rejectedFrames: 0
    )
    private(set) var framesPerSecond: Double = 0
    private(set) var isFrontCamera = true
    private(set) var imageAspect: CGFloat = 9.0 / 16.0
    var errorMessage: String?
    private(set) var saveErrorMessage: String?
    private(set) var sessionRevision = 0

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let speechPlayer: SpeechReminderPlaying
    @ObservationIgnored private var source: PoseFrameSource?
    @ObservationIgnored private var stateMachine = PostureStateMachine()
    @ObservationIgnored private var voiceGate = VoiceReminderGate()
    @ObservationIgnored private var recorder: MonitoringSessionRecorder?
    @ObservationIgnored private var collector = CalibrationCollector()
    @ObservationIgnored private var lastFrameTimestamp: TimeInterval?
    @ObservationIgnored private var lastSnapshotDate = Date.distantPast
    @ObservationIgnored private var lastRecordedState: PostureMonitorState?
    @ObservationIgnored private var didAutoStart = false

    init(settings: AppSettings = .shared, speechPlayer: SpeechReminderPlaying? = nil) {
        self.settings = settings
        self.speechPlayer = speechPlayer ?? SpeechReminderPlayer()
        self.authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }

    func autoStartIfNeeded(modelContext: ModelContext) async {
        guard !didAutoStart else { return }
        didAutoStart = true
        await start(modelContext: modelContext)
    }

    func start(modelContext: ModelContext) async {
        guard !isRunning else { return }
        errorMessage = nil
        saveErrorMessage = nil

        if input == .camera {
            if authorizationStatus == .notDetermined {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                authorizationStatus = granted ? .authorized : .denied
            }
            guard authorizationStatus == .authorized else { return }
            guard CameraPoseFrameSource.hasCameraDevice else {
                errorMessage = "当前环境没有可用摄像头，请切换到场景回放或合成骨架体验完整流程。"
                return
            }
        }

        prepareCalibrationForCurrentContext()

        let newSource: PoseFrameSource
        do {
            newSource = try makeSource(for: input)
        } catch {
            errorMessage = "无法加载回放场景：\(error.localizedDescription)"
            replayPlayer = nil
            isRunning = false
            return
        }
        source = newSource
        replayPlayer = (newSource as? ReplayPoseFrameSource)?.player
        newSource.onFrame = { [weak self] frame in
            self?.handle(frame)
        }
        if let cameraSource = newSource as? CameraPoseFrameSource {
            cameraSource.onDetectionError = { [weak self] message in
                self?.errorMessage = message
            }
        }

        stateMachine.reset()
        voiceGate.reset()
        collector.reset()
        isCalibrating = false
        calibrationProgress = collector.progress
        lastFrameTimestamp = nil
        framesPerSecond = 0
        lastRecordedState = nil
        state = .noPerson
        currentFrame = nil
        metrics = .empty

        let sessionRecorder = MonitoringSessionRecorder(context: modelContext)
        sessionRecorder.start(source: newSource.kind)
        recorder = sessionRecorder

        await newSource.start()
        isRunning = true
    }

    @discardableResult
    func stop() -> Bool {
        let wasActive = isRunning || source != nil
        source?.stop()
        source?.onFrame = nil
        source = nil
        replayPlayer = nil
        cameraSession = nil
        let saveOutcome = recorder?.finish()
        recorder = nil
        speechPlayer.stop()
        stateMachine.reset()
        voiceGate.reset()
        collector.reset()
        isCalibrating = false
        calibrationProgress = collector.progress
        isRunning = false
        state = .noPerson
        currentFrame = nil
        metrics = .empty
        framesPerSecond = 0
        lastFrameTimestamp = nil
        if let saveOutcome {
            saveErrorMessage = saveOutcome.saved ? nil : "保存失败：\(saveOutcome.errorMessage ?? "未知错误")"
        }
        if wasActive {
            sessionRevision += 1
        }
        return saveOutcome?.saved ?? false
    }

    func setInput(_ newInput: MonitorInput, modelContext: ModelContext) async {
        guard newInput != input else { return }
        let wasRunning = isRunning
        stop()
        input = newInput
        prepareCalibrationForCurrentContext()
        if wasRunning {
            await start(modelContext: modelContext)
        }
    }

    func setDemoScenario(_ scenario: DemoScenario) {
        demoScenario = scenario
    }

    func setReplayScene(_ scene: ReplayScene, modelContext: ModelContext) async {
        guard scene != replayScene else { return }
        let wasRunning = isRunning
        stop()
        replayScene = scene
        prepareCalibrationForCurrentContext()
        if wasRunning {
            await start(modelContext: modelContext)
        }
    }

    func toggleCalibration() {
        if isCalibrating {
            cancelCalibration()
            return
        }
        // 开始校准会打断当前监测：已确认异常片段先正常收尾但不算恢复，同时暂停监测计时。
        if let ended = stateMachine.endActiveEpisode(at: currentFrame?.timestamp ?? 0) {
            handleEvent(ended)
        }
        stateMachine.reset()
        recorder?.pauseMonitoring()
        state = .detecting
        collector = CalibrationCollector()
        calibrationProgress = collector.progress
        isCalibrating = true
        errorMessage = nil
    }

    private func cancelCalibration() {
        isCalibrating = false
        collector.reset()
        calibrationProgress = collector.progress
        stateMachine.reset()
        state = .detecting
        recorder?.resumeMonitoring()
    }

    /// 校准上下文：不同回放场景（不同人物/机位）、合成骨架与摄像头互不复用校准结果。
    static func calibrationContextID(for input: MonitorInput, replaySceneID: String) -> String {
        switch input {
        case .sceneReplay: "scene:\(replaySceneID)"
        case .demo: "demo"
        case .camera: "camera"
        }
    }

    private func prepareCalibrationForCurrentContext() {
        let contextID = Self.calibrationContextID(for: input, replaySceneID: replayScene.id)
        if settings.calibration.isCalibrated, SharedDefaults.calibrationContextID != contextID {
            settings.clearCalibration()
        }
        if SharedDefaults.calibrationContextID != contextID {
            SharedDefaults.calibrationContextID = contextID
        }
    }

    private func makeSource(for input: MonitorInput) throws -> PoseFrameSource {
        if input == .camera {
            let cameraSource = CameraPoseFrameSource()
            cameraSession = cameraSource.session
            isFrontCamera = cameraSource.isFrontCamera
            return cameraSource
        }
        cameraSession = nil
        isFrontCamera = false
        switch input {
        case .sceneReplay:
            return try ReplayPoseFrameSource(scene: replayScene)
        case .demo:
            let demoSource = DemoPoseFrameSource()
            demoSource.scenario = demoScenario
            return demoSource
        case .camera:
            fatalError("摄像头输入已在上面处理")
        }
    }

    func handle(_ frame: PoseFrame) {
        currentFrame = frame
        imageAspect = frame.imageAspect
        if input == .camera, errorMessage?.hasPrefix("姿态识别执行失败：") == true {
            errorMessage = nil
        }
        updateFPS(at: frame.timestamp)

        let classifier = PostureClassifier(calibration: settings.calibration)
        let frameMetrics = classifier.metrics(from: frame)
        metrics = frameMetrics

        if isCalibrating {
            collector.add(frameMetrics)
            calibrationProgress = collector.progress
            guard collector.isComplete else { return }
            guard completeCalibration() else { return }
            // 校准完成帧立即用新基准分类，避免界面在下一帧到达前短暂显示“未检测到人体”。
            let calibratedClassifier = PostureClassifier(calibration: settings.calibration)
            processMonitoringFrame(frame, metrics: frameMetrics, classifier: calibratedClassifier)
            return
        }

        processMonitoringFrame(frame, metrics: frameMetrics, classifier: classifier)
    }

    private func processMonitoringFrame(
        _ frame: PoseFrame,
        metrics frameMetrics: PostureMetrics,
        classifier: PostureClassifier
    ) {
        metrics = frameMetrics
        let classification = classifier.classify(frame)
        let step = stateMachine.step(classification, at: frame.timestamp)
        state = step.state

        recorder?.recordFrame(state: step.state, timestamp: frame.timestamp)

        for event in step.events {
            handleEvent(event)
        }

        let now = Date()
        if step.state != lastRecordedState || now.timeIntervalSince(lastSnapshotDate) >= 1 {
            lastRecordedState = step.state
            lastSnapshotDate = now
            settings.record(
                PostureSnapshot(
                    date: now,
                    state: step.state,
                    jointCount: frameMetrics.validJointCount,
                    trunkAngleDegrees: frameMetrics.trunkLeanDegrees,
                    headForwardRatio: frameMetrics.headForwardRatio,
                    source: frame.source
                )
            )
        }
    }

    /// 处理状态机事件：持久化异常片段，并按提醒间隔与所选文案风格触发语音。
    func handleEvent(_ event: PostureEvent, now: Date = .now) {
        switch event {
        case .confirmed(let info):
            recorder?.episodeConfirmed(info)
            if voiceGate.consumeConfirmedAbnormal(
                now: now,
                intervalMinutes: settings.reminderIntervalMinutes,
                voiceEnabled: settings.voiceReminderEnabled
            ) {
                speechPlayer.speak(
                    PosturePhrases.reminder(for: info.postureClass, style: settings.reminderPhraseStyle)
                )
            }
        case .recovered(let info):
            recorder?.episodeRecovered(info)
            if voiceGate.consumeRecovered(voiceEnabled: settings.voiceReminderEnabled) {
                speechPlayer.speak(
                    PosturePhrases.recovery(for: info.postureClass, style: settings.reminderPhraseStyle)
                )
            }
        case .episodeEnded(let info):
            // 仅收尾持久化片段并清除待播报恢复标记，不视为恢复，不播报恢复语音。
            recorder?.episodeRecovered(info)
            voiceGate.discardPendingRecovery()
        }
    }

    private func completeCalibration() -> Bool {
        guard let calibration = collector.makeCalibration() else {
            isCalibrating = false
            collector.reset()
            calibrationProgress = collector.progress
            recorder?.resumeMonitoring()
            state = .detecting
            errorMessage = "校准失败：未采集到足够有效帧，请保持头部与肩部（以及躯干评估时的髋部）入镜后重试。"
            return false
        }
        settings.setCalibration(calibration)
        SharedDefaults.calibrationContextID = Self.calibrationContextID(for: input, replaySceneID: replayScene.id)
        isCalibrating = false
        collector.reset()
        calibrationProgress = collector.progress
        stateMachine.reset()
        recorder?.resumeMonitoring()
        state = .detecting
        metrics = .empty
        errorMessage = nil
        return true
    }

    private func updateFPS(at timestamp: TimeInterval) {
        defer { lastFrameTimestamp = timestamp }
        guard let last = lastFrameTimestamp, timestamp > last else { return }
        let instant = 1 / (timestamp - last)
        framesPerSecond = framesPerSecond == 0 ? instant : framesPerSecond * 0.9 + instant * 0.1
    }
}
