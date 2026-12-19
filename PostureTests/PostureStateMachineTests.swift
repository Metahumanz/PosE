import Foundation
import Testing
@testable import Posture

@Suite("PostureStateMachine")
struct PostureStateMachineTests {
    private let forward = PostureClassification.posture(
        .forwardHead,
        PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: 0.36, validJointCount: 12)
    )
    private let lean = PostureClassification.posture(
        .trunkLean,
        PostureMetrics(trunkLeanDegrees: 26, headForwardRatio: 0.05, validJointCount: 12)
    )
    private let standard = PostureClassification.posture(
        .standard,
        PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: 0.05, validJointCount: 12)
    )

    @Test("短暂异常不进入疑似也不触发事件")
    func shortAbnormalIgnored() {
        var machine = PostureStateMachine()
        _ = machine.step(forward, at: 0)
        let step = machine.step(forward, at: 2.9)
        #expect(step.state == .normal)
        #expect(step.events.isEmpty)
    }

    @Test("持续异常：3 秒疑似、6 秒确认并仅触发一次")
    func continuousAbnormalConfirmsOnce() {
        var machine = PostureStateMachine()
        _ = machine.step(forward, at: 0)

        let suspectStep = machine.step(forward, at: 3.0)
        #expect(suspectStep.state == .suspect(.forwardHead))
        #expect(suspectStep.events.isEmpty)

        let confirmStep = machine.step(forward, at: 6.0)
        #expect(confirmStep.state == .confirmed(.forwardHead))
        #expect(confirmStep.events.count == 1)
        guard case .confirmed(let episode) = confirmStep.events.first else {
            Issue.record("期望 confirmed 事件")
            return
        }
        #expect(episode.postureClass == .forwardHead)
        #expect(episode.startedAt == 0)
        #expect(episode.confirmedAt == 6.0)

        let repeated = machine.step(forward, at: 9.0)
        #expect(repeated.state == .confirmed(.forwardHead))
        #expect(repeated.events.isEmpty)
    }

    @Test("累计异常不足 6 秒时确认后按新的起点重新累计")
    func confirmationResetsOnNormal() {
        var machine = PostureStateMachine()
        _ = machine.step(forward, at: 0)
        let normal = machine.step(standard, at: 2.0)
        #expect(normal.state == .normal)
        #expect(normal.events.isEmpty)

        _ = machine.step(forward, at: 3.0)
        let suspect = machine.step(forward, at: 6.1)
        #expect(suspect.state == .suspect(.forwardHead))
        let stillSuspect = machine.step(forward, at: 8.9)
        #expect(stillSuspect.state == .suspect(.forwardHead))
        #expect(stillSuspect.events.isEmpty)
        let confirm = machine.step(forward, at: 9.0)
        #expect(confirm.state == .confirmed(.forwardHead))
        #expect(confirm.events.count == 1)
    }

    @Test("已确认后需连续正常达到恢复时长才恢复，提醒不重复")
    func recoveryRequiresContinuousNormal() {
        var machine = PostureStateMachine()
        _ = machine.step(forward, at: 0)
        let confirm = machine.step(forward, at: 6.0)
        #expect(confirm.state == .confirmed(.forwardHead))

        let shortNormal = machine.step(standard, at: 7.0)
        #expect(shortNormal.state == .confirmed(.forwardHead))
        #expect(shortNormal.events.isEmpty)

        // 恢复期内异常回归，继续同一片段
        let abnormalAgain = machine.step(forward, at: 7.8)
        #expect(abnormalAgain.state == .confirmed(.forwardHead))
        #expect(abnormalAgain.events.isEmpty)

        let normalStart = machine.step(standard, at: 8.0)
        #expect(normalStart.state == .confirmed(.forwardHead))
        let stillHolding = machine.step(standard, at: 9.4)
        #expect(stillHolding.state == .confirmed(.forwardHead))
        #expect(stillHolding.events.isEmpty)

        let recovered = machine.step(standard, at: 9.5)
        #expect(recovered.state == .normal)
        #expect(recovered.events.count == 1)
        guard case .recovered(let episode) = recovered.events.first else {
            Issue.record("期望 recovered 事件")
            return
        }
        #expect(episode.postureClass == .forwardHead)
        #expect(episode.startedAt == 0)
        #expect(episode.confirmedAt == 6.0)
        #expect(episode.endedAt == 8.0)

        // 恢复后再次异常可重新触发提醒
        _ = machine.step(forward, at: 20)
        let secondConfirm = machine.step(forward, at: 26)
        #expect(secondConfirm.events.count == 1)
        guard case .confirmed(let secondEpisode) = secondConfirm.events.first else {
            Issue.record("期望第二次 confirmed 事件")
            return
        }
        #expect(secondEpisode.startedAt == 20)
    }

    @Test("已确认片段在无人或类别切换时收尾，但不视为真正恢复")
    func episodeEndsOnNoPersonOrClassSwitch() {
        var machine = PostureStateMachine()
        _ = machine.step(forward, at: 0)
        _ = machine.step(forward, at: 6.0)

        let noPerson = machine.step(.noPerson, at: 7.0)
        #expect(noPerson.state == .noPerson)
        guard case .episodeEnded(let first) = noPerson.events.first else {
            Issue.record("期望 episodeEnded 事件")
            return
        }
        #expect(first.endedAt == 7.0)

        // 类别切换：新异常为独立片段，旧类别片段结束不是恢复
        _ = machine.step(lean, at: 10.0)
        let leanConfirm = machine.step(lean, at: 16.0)
        #expect(leanConfirm.state == .confirmed(.trunkLean))
        #expect(leanConfirm.events.count == 1)

        let switched = machine.step(forward, at: 17.0)
        #expect(switched.state == .normal)
        #expect(switched.events.count == 1)
        guard case .episodeEnded(let ended) = switched.events.first else {
            Issue.record("期望旧类别 episodeEnded 事件")
            return
        }
        #expect(ended.postureClass == .trunkLean)
        #expect(ended.endedAt == 17.0)

        let newSuspect = machine.step(forward, at: 20.0)
        #expect(newSuspect.state == .suspect(.forwardHead))
    }

    @Test("指标丢失与开始校准打断异常只收尾片段，不产生恢复事件")
    func episodeEndsOnMetricLossAndCalibrationInterrupt() {
        let headOnlyForward = PostureClassification.posture(
            .forwardHead,
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.36, validJointCount: 5)
        )
        let trunkOnlyStandard = PostureClassification.posture(
            .standard,
            PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: nil, validJointCount: 6)
        )
        var machine = PostureStateMachine()
        _ = machine.step(headOnlyForward, at: 0)
        _ = machine.step(headOnlyForward, at: 6)
        let metricLost = machine.step(trunkOnlyStandard, at: 7)
        guard case .episodeEnded(let ended) = metricLost.events.first else {
            Issue.record("指标丢失应仅结束片段而非恢复")
            return
        }
        #expect(ended.endedAt == 7)

        _ = machine.step(headOnlyForward, at: 10)
        _ = machine.step(headOnlyForward, at: 16)
        let interrupted = machine.endActiveEpisode(at: 17)
        guard case .episodeEnded(let calibrationEnded) = interrupted else {
            Issue.record("开始校准应收尾已确认片段但不产生恢复事件")
            return
        }
        #expect(calibrationEnded.postureClass == .forwardHead)
        #expect(calibrationEnded.endedAt == 17)
        #expect(machine.endActiveEpisode(at: 18) == nil)
    }

    @Test("数据不足时进入检测中并结束异常片段")
    func insufficientDataState() {
        var machine = PostureStateMachine()
        let step = machine.step(.insufficientData, at: 1.0)
        #expect(step.state == .detecting)
        #expect(step.events.isEmpty)
    }

    @Test("局部指标正常时显示未评估维度，不误报为全身姿态良好")
    func partialNormalStateMarksUnassessedMetric() {
        let headOnlyStandard = PostureClassification.posture(
            .standard,
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.05, validJointCount: 5)
        )
        let trunkOnlyStandard = PostureClassification.posture(
            .standard,
            PostureMetrics(trunkLeanDegrees: 2, headForwardRatio: nil, validJointCount: 6)
        )

        var headMachine = PostureStateMachine()
        let headStep = headMachine.step(headOnlyStandard, at: 0)
        #expect(headStep.state == .partialNormal(.headOnly))
        #expect(headStep.state.displayName.contains("未评估"))
        #expect(headStep.state != .normal)

        var trunkMachine = PostureStateMachine()
        let trunkStep = trunkMachine.step(trunkOnlyStandard, at: 0)
        #expect(trunkStep.state == .partialNormal(.trunkOnly))
        #expect(trunkStep.state.displayName.contains("未评估"))
        #expect(trunkStep.state != .normal)
    }

    @Test("髋部遮挡的头颈异常保留时间去抖、确认与恢复为局部正常")
    func partialHeadAbnormalUsesTimeDebounce() {
        let headOnlyForward = PostureClassification.posture(
            .forwardHead,
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.36, validJointCount: 5)
        )
        let headOnlyStandard = PostureClassification.posture(
            .standard,
            PostureMetrics(trunkLeanDegrees: nil, headForwardRatio: 0.06, validJointCount: 5)
        )
        var machine = PostureStateMachine()
        _ = machine.step(headOnlyForward, at: 0)
        let stillDebouncing = machine.step(headOnlyForward, at: 2.9)
        #expect(stillDebouncing.state == .partialNormal(.headOnly))
        #expect(stillDebouncing.events.isEmpty)

        let suspect = machine.step(headOnlyForward, at: 3.0)
        #expect(suspect.state == .suspect(.forwardHead))
        #expect(suspect.events.isEmpty)

        let confirm = machine.step(headOnlyForward, at: 6.0)
        #expect(confirm.state == .confirmed(.forwardHead))
        #expect(confirm.events.count == 1)
        guard case .confirmed(let episode) = confirm.events.first else {
            Issue.record("期望 confirmed 事件")
            return
        }
        #expect(episode.peakHeadForwardRatio == 0.36)
        #expect(episode.peakAngleDegrees == nil)

        _ = machine.step(headOnlyStandard, at: 7.0)
        let recovered = machine.step(headOnlyStandard, at: 8.5)
        #expect(recovered.state == .partialNormal(.headOnly))
        #expect(recovered.events.count == 1)
        guard case .recovered(let ended) = recovered.events.first else {
            Issue.record("期望 recovered 事件")
            return
        }
        #expect(ended.endedAt == 7.0)
    }

    @Test("局部正常状态可持久化为快照并保持未评估语义")
    func partialStateSnapshotCodable() throws {
        let snapshot = PostureSnapshot(
            date: Date(timeIntervalSince1970: 0),
            state: .partialNormal(.headOnly),
            jointCount: 5,
            trunkAngleDegrees: nil,
            headForwardRatio: 0.08
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(PostureSnapshot.self, from: data)
        #expect(decoded == snapshot)
        #expect(decoded.state.displayName.contains("未评估"))
    }

    @Test("异常片段分别记录躯干角峰值与头前倾比峰值")
    func episodeRecordsMatchingPeaks() {
        let forwardSmall = PostureClassification.posture(
            .forwardHead,
            PostureMetrics(trunkLeanDegrees: 1, headForwardRatio: 0.24, validJointCount: 12)
        )
        let forwardLarge = PostureClassification.posture(
            .forwardHead,
            PostureMetrics(trunkLeanDegrees: 3, headForwardRatio: 0.41, validJointCount: 12)
        )
        var machine = PostureStateMachine()
        _ = machine.step(forwardSmall, at: 0)
        _ = machine.step(forwardLarge, at: 2)
        let confirm = machine.step(forwardLarge, at: 6)
        guard case .confirmed(let episode) = confirm.events.first else {
            Issue.record("期望 confirmed 事件")
            return
        }
        #expect(episode.peakHeadForwardRatio == 0.41)
        // 躯干角峰值独立保留，但颈部前倾展示应使用头前倾比
        #expect(episode.peakAngleDegrees == 3)

        let leanLarge = PostureClassification.posture(
            .trunkLean,
            PostureMetrics(trunkLeanDegrees: 31, headForwardRatio: 0.07, validJointCount: 12)
        )
        _ = machine.step(.noPerson, at: 7)
        _ = machine.step(leanLarge, at: 10)
        let leanConfirm = machine.step(leanLarge, at: 16)
        guard case .confirmed(let leanEpisode) = leanConfirm.events.first else {
            Issue.record("期望躯干倾斜 confirmed 事件")
            return
        }
        #expect(leanEpisode.postureClass == .trunkLean)
        #expect(leanEpisode.peakAngleDegrees == 31)
        #expect(leanEpisode.peakHeadForwardRatio == 0.07)
    }
}
