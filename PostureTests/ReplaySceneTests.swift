import Foundation
import SwiftData
import Testing
@testable import Posture

@Suite("ReplayScenes")
struct ReplaySceneTests {
    @Test("内置场景时间序列可解码、仅含时间戳与关键点且无预设分类标签")
    func bundledTimelinesDecodeWithoutPresetLabels() throws {
        for scene in ReplaySceneCatalog.all {
            let timeline = try ReplaySceneLoader.loadTimeline(for: scene, bundle: .main)
            #expect(timeline.id == scene.id)
            #expect(timeline.frames.count > 50)
            #expect(timeline.imageAspect > 0)
            #expect(ReplaySceneLoader.videoURL(for: scene, bundle: .main) != nil)

            let frames = timeline.poseFrames()
            #expect(frames.count == timeline.frames.count)
            #expect(frames.allSatisfy { $0.source == .sceneReplay })
            #expect(frames.allSatisfy { !$0.joints.isEmpty })
            for (earlier, later) in zip(frames, frames.dropFirst()) {
                #expect(later.timestamp > earlier.timestamp)
            }

            let data = try Data(contentsOf: #require(ReplaySceneLoader.timelineURL(for: scene, bundle: .main)))
            let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(json["classification"] == nil)
            #expect(json["postureClass"] == nil)
            #expect(json["postureLabel"] == nil)
            let rawFrames = try #require(json["frames"] as? [[String: Any]])
            let frameKeys = Set(rawFrames.flatMap(\.keys))
            #expect(frameKeys == ["joints", "timestamp"])
            let rawJoints = try #require(rawFrames.first?["joints"] as? [[String: Any]])
            let jointKeys = Set(rawJoints.flatMap(\.keys))
            #expect(jointKeys == ["confidence", "name", "x", "y"])
        }
    }

    @Test("关键点通过正式分类与状态机：长椅不触发确认异常，瘫坐后仰实时确认躯干倾斜")
    func productionPipelineClassifiesKeypoints() throws {
        let benchFrames = try ReplaySceneLoader.loadTimeline(for: ReplaySceneCatalog.benchPhone, bundle: .main).poseFrames()
        let slouchFrames = try ReplaySceneLoader.loadTimeline(for: ReplaySceneCatalog.slouchRecline, bundle: .main).poseFrames()
        let classifier = PostureClassifier(calibration: .uncalibrated)

        let benchEvents = events(for: benchFrames, classifier: classifier)
        #expect(!benchEvents.contains { if case .confirmed = $0 { true } else { false } })

        let benchCounts = classificationCounts(for: benchFrames, classifier: classifier)
        #expect((benchCounts[.standard] ?? 0) > benchFrames.count * 3 / 4)

        let slouchConfirmed = events(for: slouchFrames, classifier: classifier).compactMap { event -> AbnormalEpisodeInfo? in
            if case .confirmed(let info) = event { return info }
            return nil
        }
        let first: AbnormalEpisodeInfo = try #require(slouchConfirmed.first)
        #expect(first.postureClass == PostureClass.trunkLean)
        #expect(abs(first.confirmedAt - 7.2) < 0.6)
        #expect(first.peakAngleDegrees != nil)
    }

    @Test("办公桌场景髋部遮挡时仅评估头颈，可完成同场景校准并正常监测")
    func officeSceneHeadOnlyMonitoring() throws {
        let scene = ReplaySceneCatalog.officeDesk
        let frames = try ReplaySceneLoader.loadTimeline(for: scene, bundle: .main).poseFrames()
        #expect(frames.count > 50)

        let classifier = PostureClassifier(calibration: .uncalibrated)
        let metrics = frames.map { classifier.metrics(from: $0) }
        #expect(metrics.allSatisfy { $0.trunkLeanDegrees == nil })
        #expect(metrics.allSatisfy { $0.headForwardRatio != nil })
        #expect(metrics.allSatisfy { $0.evaluationScope == .headOnly })
        #expect(frames.allSatisfy { classifier.classify($0).evaluationScope == .headOnly })

        var collector = CalibrationCollector(requiredFrames: 20)
        for metric in metrics.prefix(20) {
            let accepted = collector.add(metric)
            #expect(accepted)
        }
        let calibration = try #require(collector.makeCalibration())
        #expect(calibration.isCalibrated)
        #expect(calibration.baselineHeadForwardRatio != nil)
        #expect(calibration.baselineTrunkLeanDegrees == nil)
        #expect(calibration.calibrationScope == .headOnly)

        let calibrated = PostureClassifier(calibration: calibration)
        var machine = PostureStateMachine()
        var states: [PostureMonitorState] = []
        var events: [PostureEvent] = []
        for frame in frames {
            let step = machine.step(calibrated.classify(frame), at: frame.timestamp)
            states.append(step.state)
            events.append(contentsOf: step.events)
        }
        #expect(events.isEmpty)
        #expect(states.allSatisfy { $0 == .partialNormal(.headOnly) })
        #expect(!states.contains(.normal))
        #expect(!states.contains(.detecting))
    }

    @Test("同一场景内参考姿态校准后，正式分类在长椅场景保持标准")
    func sameSceneCalibrationKeepsBenchStandard() throws {
        let benchFrames = try ReplaySceneLoader.loadTimeline(for: ReplaySceneCatalog.benchPhone, bundle: .main).poseFrames()
        let baseClassifier = PostureClassifier(calibration: .uncalibrated)
        var collector = CalibrationCollector(requiredFrames: 20)
        for frame in benchFrames {
            collector.add(baseClassifier.metrics(from: frame))
            if collector.isComplete { break }
        }
        let calibration = try #require(collector.makeCalibration())
        #expect(calibration.isCalibrated)

        let calibrated = PostureClassifier(calibration: calibration)
        #expect(!events(for: benchFrames, classifier: calibrated).contains { if case .confirmed = $0 { true } else { false } })
        let counts = classificationCounts(for: benchFrames, classifier: calibrated)
        #expect((counts[.standard] ?? 0) > benchFrames.count / 2)
        #expect((counts[.standard] ?? 0) > (counts[.forwardHead] ?? 0))
    }

    @Test("切换回放场景或输入源不复用其他人物或机位的校准结果")
    @MainActor
    func calibrationIsScopedToSceneAndInput() async throws {
        let benchFrames = try ReplaySceneLoader.loadTimeline(for: ReplaySceneCatalog.benchPhone, bundle: .main).poseFrames()
        let baseClassifier = PostureClassifier(calibration: .uncalibrated)
        var collector = CalibrationCollector(requiredFrames: 20)
        for frame in benchFrames {
            collector.add(baseClassifier.metrics(from: frame))
            if collector.isComplete { break }
        }
        let benchCalibration = try #require(collector.makeCalibration())

        let settings = AppSettings.shared
        let savedCalibration = settings.calibration
        let savedContext = SharedDefaults.calibrationContextID
        defer {
            if savedCalibration.isCalibrated {
                settings.setCalibration(savedCalibration)
            } else {
                settings.clearCalibration()
            }
            SharedDefaults.calibrationContextID = savedContext
        }

        let container = try ModelContainer(
            for: MonitoringSessionRecord.self, PostureEpisodeRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)

        // 长椅场景校准后切到瘫坐后仰（不同人物/机位）：校准必须清除
        settings.setCalibration(benchCalibration)
        SharedDefaults.calibrationContextID = "scene:bench_phone"
        let model = PoseMonitorViewModel(settings: settings)
        await model.setReplayScene(ReplaySceneCatalog.slouchRecline, modelContext: context)
        #expect(settings.calibration == .uncalibrated)
        #expect(SharedDefaults.calibrationContextID == "scene:slouch_recline")

        // 再次设置长椅校准后切到合成骨架：不同输入源不复用
        settings.setCalibration(benchCalibration)
        SharedDefaults.calibrationContextID = "scene:bench_phone"
        await model.setInput(.demo, modelContext: context)
        #expect(settings.calibration == .uncalibrated)
        #expect(SharedDefaults.calibrationContextID == "demo")

        // 同一长椅场景的上下文标识一致，切换回同一场景时保留其校准
        let benchContext = PoseMonitorViewModel.calibrationContextID(for: .sceneReplay, replaySceneID: ReplaySceneCatalog.benchPhone.id)
        let slouchContext = PoseMonitorViewModel.calibrationContextID(for: .sceneReplay, replaySceneID: ReplaySceneCatalog.slouchRecline.id)
        let cameraContext = PoseMonitorViewModel.calibrationContextID(for: .camera, replaySceneID: ReplaySceneCatalog.benchPhone.id)
        #expect(benchContext == "scene:bench_phone")
        #expect(benchContext != slouchContext)
        #expect(benchContext != cameraContext)

        // 默认场景回放（办公桌笔记本）重新进入时保留该场景校准
        #expect(ReplaySceneCatalog.defaultScene == ReplaySceneCatalog.officeDesk)
        let defaultContext = PoseMonitorViewModel.calibrationContextID(
            for: .sceneReplay,
            replaySceneID: ReplaySceneCatalog.defaultScene.id
        )
        settings.setCalibration(benchCalibration)
        SharedDefaults.calibrationContextID = defaultContext
        let defaultModel = PoseMonitorViewModel(settings: settings)
        await defaultModel.start(modelContext: context)
        defer { defaultModel.stop() }
        #expect(defaultModel.input == .sceneReplay)
        #expect(defaultModel.replayScene == ReplaySceneCatalog.defaultScene)
        #expect(settings.calibration == benchCalibration)
        #expect(SharedDefaults.calibrationContextID == defaultContext)
    }

    @Test("场景回放与合成骨架计入模拟记录，不混入真实统计")
    func originMappingKeepsSimulatedSeparate() {
        #expect(RecordOrigin(poseSource: .sceneReplay) == .simulated)
        #expect(RecordOrigin(poseSource: .demo) == .simulated)
        #expect(RecordOrigin(poseSource: .camera) == .real)
        #expect(RecordOrigin(poseSource: .video) == nil)
        #expect(RecordOrigin(poseSource: .image) == nil)
        #expect(PoseSourceKind.sceneReplay.isSimulated)
        #expect(PoseSourceKind.demo.isSimulated)
        #expect(!PoseSourceKind.camera.isSimulated)
        #expect(RecordOrigin.simulated.reportNotice.contains("场景回放"))
        #expect(RecordOrigin.real.reportNotice.contains("真实"))
    }

    private func events(for frames: [PoseFrame], classifier: PostureClassifier) -> [PostureEvent] {
        var machine = PostureStateMachine()
        var result: [PostureEvent] = []
        for frame in frames {
            let step = machine.step(classifier.classify(frame), at: frame.timestamp)
            result.append(contentsOf: step.events)
        }
        return result
    }

    private func classificationCounts(
        for frames: [PoseFrame],
        classifier: PostureClassifier
    ) -> [PostureClass: Int] {
        var counts: [PostureClass: Int] = [:]
        for frame in frames {
            if case .posture(let postureClass, _) = classifier.classify(frame) {
                counts[postureClass, default: 0] += 1
            }
        }
        return counts
    }
}
