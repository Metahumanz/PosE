import Foundation
import SwiftData
import Testing
@testable import Posture

private struct SaveFailure: LocalizedError {
    var errorDescription: String? { "磁盘写入失败" }
}

@Suite("MonitoringSessionRecorder")
@MainActor
struct MonitoringSessionRecorderTests {
    @Test("记录会话帧计数、异常片段并持久化")
    func recordsSessionAndEpisodes() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 1_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .demo)
        for index in 0..<5 {
            recorder.recordFrame(state: .normal, timestamp: Double(index))
        }
        recorder.recordFrame(state: .suspect(.forwardHead), timestamp: 5)
        recorder.recordFrame(state: .confirmed(.forwardHead), timestamp: 6.5)

        let info = AbnormalEpisodeInfo(
            postureClass: .forwardHead,
            startedAt: 10,
            confirmedAt: 16,
            endedAt: 20,
            peakAngleDegrees: 8,
            peakHeadForwardRatio: 0.41
        )
        recorder.episodeConfirmed(info)
        recorder.episodeRecovered(info)
        recorder.finish(at: start.addingTimeInterval(30))

        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        #expect(sessions.count == 1)
        let session = try #require(sessions.first)
        #expect(session.totalFrames == 7)
        #expect(session.standardFrames == 5)
        #expect(session.suspectFrames == 1)
        #expect(session.confirmedFrames == 1)
        #expect(session.confirmedEpisodeCount == 1)
        // 实际持续时间：0→1→2→3→4 为 4 秒标准；4→5 为 1 秒疑似；5→6.5 为 1.5 秒确认
        #expect(abs(session.standardSeconds - 4) < 0.0001)
        #expect(abs(session.suspectSeconds - 1) < 0.0001)
        #expect(abs(session.confirmedSeconds - 1.5) < 0.0001)
        #expect(abs(session.noPersonSeconds) < 0.0001)
        #expect(session.source == .demo)
        #expect(session.endedAt == start.addingTimeInterval(30))
        #expect(session.episodes.count == 1)

        let episode = try #require(session.episodes.first)
        #expect(episode.postureClass == .forwardHead)
        #expect(episode.startedAt == start.addingTimeInterval(10))
        #expect(episode.confirmedAt == start.addingTimeInterval(16))
        #expect(episode.endedAt == start.addingTimeInterval(20))
        #expect(episode.peakAngleDegrees == 8)
        #expect(episode.peakHeadForwardRatio == 0.41)
        #expect(episode.peakSummaryText == "头前倾比峰值 0.41")
        #expect(abs(episode.duration - 10) < 0.001)
    }

    @Test("部分指标正常计入标准时长，不计入异常")
    func partialNormalCountsAsStandardTime() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 1_500)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .sceneReplay)
        recorder.recordFrame(state: .partialNormal(.headOnly), timestamp: 0)
        recorder.recordFrame(state: .partialNormal(.headOnly), timestamp: 1)
        recorder.finish(at: start.addingTimeInterval(2))

        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        #expect(session.totalFrames == 2)
        #expect(session.standardFrames == 2)
        #expect(abs(session.standardSeconds - 1) < 0.0001)
        #expect(session.suspectFrames == 0)
        #expect(session.confirmedFrames == 0)
        #expect(session.noPersonFrames == 0)
    }

    @Test("旧记录缺少头前倾比时如实显示无数据")
    func legacyEpisodePeakSummary() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 3_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .demo)
        recorder.episodeConfirmed(AbnormalEpisodeInfo(
            postureClass: .forwardHead,
            startedAt: 1,
            confirmedAt: 7,
            endedAt: 12,
            peakAngleDegrees: 0
        ))
        recorder.finish(at: start.addingTimeInterval(20))

        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        #expect(session.endedAt == start.addingTimeInterval(20))
        let episode = try #require(session.episodes.first)
        #expect(episode.peakHeadForwardRatio == nil)
        #expect(episode.peakSummaryText == "峰值 无数据")

        // 躯干倾斜的旧记录仍用已有角度峰值；缺少角度时同样显示无数据
        let leanWithAngle = PostureEpisodeRecord(
            postureClass: .trunkLean,
            startedAt: start,
            confirmedAt: start,
            peakAngleDegrees: 28
        )
        #expect(leanWithAngle.peakSummaryText == "峰值 28°")
        let leanWithoutPeak = PostureEpisodeRecord(
            postureClass: .trunkLean,
            startedAt: start,
            confirmedAt: start
        )
        #expect(leanWithoutPeak.peakSummaryText == "峰值 无数据")
    }

    @Test("结束时会话中未恢复的异常片段以结束时间收尾")
    func finishClosesActiveEpisode() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 2_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .demo)
        recorder.episodeConfirmed(AbnormalEpisodeInfo(
            postureClass: .trunkLean,
            startedAt: 2,
            confirmedAt: 8,
            endedAt: nil,
            peakAngleDegrees: 27.5
        ))
        let finishDate = start.addingTimeInterval(40)
        recorder.finish(at: finishDate)

        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        #expect(session.endedAt == finishDate)
        let episode = try #require(session.episodes.first)
        #expect(episode.postureClass == .trunkLean)
        #expect(episode.endedAt == finishDate)
        #expect(episode.peakAngleDegrees == 27.5)
    }

    @Test("校准期间暂停监测计时，恢复后重新建立时间基准")
    func pauseMonitoringExcludesCalibrationTime() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 4_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .demo)
        recorder.recordFrame(state: .normal, timestamp: 0)
        recorder.recordFrame(state: .normal, timestamp: 1)
        recorder.pauseMonitoring()
        // 校准期间即使误调用 recordFrame 也不累计任何状态时长
        recorder.recordFrame(state: .normal, timestamp: 10)
        recorder.recordFrame(state: .confirmed(.trunkLean), timestamp: 11)
        recorder.resumeMonitoring()
        recorder.recordFrame(state: .normal, timestamp: 12)
        recorder.recordFrame(state: .normal, timestamp: 13)
        let outcome = recorder.finish(at: start.addingTimeInterval(20))

        #expect(outcome.saved)
        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        #expect(session.totalFrames == 4)
        #expect(abs(session.standardSeconds - 2) < 0.0001)
        #expect(session.confirmedFrames == 0)
        #expect(abs(session.confirmedSeconds) < 0.0001)
        #expect(abs(session.noPersonSeconds) < 0.0001)
    }

    @Test("校准打断已确认异常片段只收尾一次，不丢失不重复")
    func calibrationInterruptClosesEpisodeOnce() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 5_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)

        recorder.start(source: .demo)
        recorder.episodeConfirmed(AbnormalEpisodeInfo(
            postureClass: .forwardHead,
            startedAt: 1,
            confirmedAt: 7,
            endedAt: nil,
            peakHeadForwardRatio: 0.31
        ))
        recorder.pauseMonitoring()
        recorder.episodeRecovered(AbnormalEpisodeInfo(
            postureClass: .forwardHead,
            startedAt: 1,
            confirmedAt: 7,
            endedAt: 9,
            peakHeadForwardRatio: 0.31
        ))
        recorder.resumeMonitoring()
        let finishDate = start.addingTimeInterval(30)
        recorder.finish(at: finishDate)

        let sessions = try context.fetch(FetchDescriptor<MonitoringSessionRecord>())
        let session = try #require(sessions.first)
        #expect(session.confirmedEpisodeCount == 1)
        #expect(session.episodes.count == 1)
        let episode = try #require(session.episodes.first)
        #expect(episode.endedAt == start.addingTimeInterval(9))
        #expect(episode.endedAt != finishDate)
    }

    @Test("finish 返回真实保存成功结果")
    func finishReportsSaveSuccess() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 6_000)
        let recorder = MonitoringSessionRecorder(context: context, sessionStartDate: start)
        recorder.start(source: .camera)
        recorder.recordFrame(state: .normal, timestamp: 0)
        let outcome = recorder.finish(at: start.addingTimeInterval(3))

        #expect(outcome.saved)
        #expect(outcome.errorMessage == nil)
        let verifyContext = ModelContext(container)
        let sessions = try verifyContext.fetch(FetchDescriptor<MonitoringSessionRecord>())
        #expect(sessions.count == 1)
    }

    @Test("持久化失败时 finish 返回失败结果且不误报成功")
    func finishReportsSaveFailure() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let start = Date(timeIntervalSince1970: 7_000)
        let recorder = MonitoringSessionRecorder(
            context: context,
            sessionStartDate: start,
            saveHandler: { _ in throw SaveFailure() }
        )
        recorder.start(source: .demo)
        recorder.recordFrame(state: .normal, timestamp: 0)
        let outcome = recorder.finish(at: start.addingTimeInterval(3))

        #expect(!outcome.saved)
        #expect(outcome.errorMessage?.contains("磁盘写入失败") == true)
        let verifyContext = ModelContext(container)
        let sessions = try verifyContext.fetch(FetchDescriptor<MonitoringSessionRecord>())
        #expect(sessions.isEmpty)
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: MonitoringSessionRecord.self, PostureEpisodeRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
