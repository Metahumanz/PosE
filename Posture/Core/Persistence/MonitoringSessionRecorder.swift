import Foundation
import SwiftData

/// 一次监测会话的 SwiftData 记录器：维护会话帧计数与已确认异常片段。
@MainActor
final class MonitoringSessionRecorder {
    private let context: ModelContext
    let sessionStartDate: Date
    private(set) var session: MonitoringSessionRecord?
    private var activeEpisode: PostureEpisodeRecord?
    private var lastFrameTimestamp: TimeInterval?

    init(context: ModelContext, sessionStartDate: Date = .now) {
        self.context = context
        self.sessionStartDate = sessionStartDate
    }

    func start(source: PoseSourceKind) {
        let record = MonitoringSessionRecord(startedAt: sessionStartDate, source: source)
        context.insert(record)
        session = record
        save()
    }

    /// 按帧时间戳累积各状态的实际持续时间（秒），不依赖固定帧率。
    func recordFrame(state: PostureMonitorState, timestamp: TimeInterval) {
        guard let session else { return }
        session.totalFrames += 1
        let delta: TimeInterval
        if let last = lastFrameTimestamp {
            delta = max(0, timestamp - last)
        } else {
            delta = 0
        }
        lastFrameTimestamp = timestamp

        switch state {
        case .normal, .partialNormal:
            // 局部指标正常也属于有效监测时长；未评估维度仅在界面明确标注，不计入异常。
            session.standardFrames += 1
            session.standardSeconds += delta
        case .suspect:
            session.suspectFrames += 1
            session.suspectSeconds += delta
        case .confirmed:
            session.confirmedFrames += 1
            session.confirmedSeconds += delta
        case .noPerson, .detecting:
            session.noPersonFrames += 1
            session.noPersonSeconds += delta
        }
    }

    func episodeConfirmed(_ info: AbnormalEpisodeInfo) {
        guard let session else { return }
        let record = PostureEpisodeRecord(
            postureClass: info.postureClass,
            startedAt: sessionStartDate.addingTimeInterval(info.startedAt),
            confirmedAt: sessionStartDate.addingTimeInterval(info.confirmedAt),
            endedAt: nil,
            peakAngleDegrees: info.peakAngleDegrees,
            peakHeadForwardRatio: info.peakHeadForwardRatio
        )
        record.session = session
        context.insert(record)
        session.confirmedEpisodeCount += 1
        activeEpisode = record
        save()
    }

    func episodeRecovered(_ info: AbnormalEpisodeInfo) {
        guard let activeEpisode else { return }
        if let endedAt = info.endedAt {
            activeEpisode.endedAt = sessionStartDate.addingTimeInterval(endedAt)
        }
        if let peak = info.peakAngleDegrees {
            activeEpisode.peakAngleDegrees = peak
        }
        if let peakRatio = info.peakHeadForwardRatio {
            activeEpisode.peakHeadForwardRatio = peakRatio
        }
        self.activeEpisode = nil
        save()
    }

    func finish(at date: Date = .now) {
        guard let session else { return }
        session.endedAt = date
        if let activeEpisode {
            activeEpisode.endedAt = date
            self.activeEpisode = nil
        }
        save()
    }

    private func save() {
        try? context.save()
    }
}
