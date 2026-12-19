import AVFoundation
import CoreMedia
import QuartzCore

/// 场景回放数据源：同步播放真实视频，并按真实帧时间戳回放 macOS Vision 预处理的关键点。
/// 所有校准、分类、状态机、语音提醒与记录均复用正式管线，此处不产生任何分类结果。
@MainActor
final class ReplayPoseFrameSource: PoseFrameSource {
    let kind: PoseSourceKind = .sceneReplay
    var onFrame: ((PoseFrame) -> Void)?

    let scene: ReplayScene
    let timeline: ReplaySceneTimeline
    let player: AVPlayer

    private let frames: [PoseFrame]
    private let imageAspect: CGFloat
    private let loopDuration: TimeInterval
    private var timeObserver: Any?
    private var loopTask: Task<Void, Never>?
    private var startTime: CFTimeInterval = 0
    private var nextFrameIndex = 0
    private var isLooping = false
    private var isRunning = false
    private let frameLeadTolerance: TimeInterval = 0.05

    init(scene: ReplayScene, bundle: Bundle = .main) throws {
        self.scene = scene
        guard let videoURL = ReplaySceneLoader.videoURL(for: scene, bundle: bundle) else {
            throw ReplaySceneError.missingVideo(scene.id)
        }
        let timeline = try ReplaySceneLoader.loadTimeline(for: scene, bundle: bundle)
        let frames = timeline.poseFrames()
        guard !frames.isEmpty else {
            throw ReplaySceneError.emptyTimeline(scene.id)
        }
        self.timeline = timeline
        self.frames = frames
        self.imageAspect = CGFloat(timeline.imageAspect > 0 ? timeline.imageAspect : 9.0 / 16.0)
        let lastTimestamp = frames.last?.timestamp ?? 0
        self.loopDuration = max(timeline.duration, lastTimestamp + 0.1)

        let player = AVPlayer(url: videoURL)
        player.isMuted = true
        player.actionAtItemEnd = .none
        self.player = player
    }

    func start() async {
        guard !isRunning else { return }
        isRunning = true
        startTime = CACurrentMediaTime()
        nextFrameIndex = 0
        isLooping = false

        _ = await player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        let interval = CMTime(value: 1, timescale: 30)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let mediaSeconds = time.seconds
            Task { @MainActor [weak self] in
                self?.tick(mediaTime: mediaSeconds)
            }
        }
        player.play()
    }

    func stop() {
        isRunning = false
        loopTask?.cancel()
        loopTask = nil
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        player.pause()
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        isLooping = false
        nextFrameIndex = 0
    }

    private func tick(mediaTime: TimeInterval) {
        guard isRunning, !isLooping else { return }
        if !mediaTime.isFinite || mediaTime >= loopDuration - 0.04 {
            restartLoop()
            return
        }
        let elapsed = CACurrentMediaTime() - startTime
        while nextFrameIndex < frames.count,
              frames[nextFrameIndex].timestamp <= mediaTime + frameLeadTolerance {
            let frame = frames[nextFrameIndex]
            nextFrameIndex += 1
            onFrame?(
                PoseFrame(
                    timestamp: elapsed,
                    joints: frame.joints,
                    imageAspect: imageAspect,
                    source: .sceneReplay
                )
            )
        }
    }

    /// 视频循环到开头时清空上一轮骨架，并按单调递增的会话时间继续回放。
    private func restartLoop() {
        isLooping = true
        nextFrameIndex = 0
        player.pause()
        let elapsed = CACurrentMediaTime() - startTime
        onFrame?(
            PoseFrame(
                timestamp: elapsed,
                joints: [],
                imageAspect: imageAspect,
                source: .sceneReplay
            )
        )
        loopTask?.cancel()
        loopTask = Task { @MainActor [weak self] in
            guard let self else { return }
            _ = await self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
            guard !Task.isCancelled, self.isRunning else { return }
            self.isLooping = false
            self.player.play()
        }
    }
}
