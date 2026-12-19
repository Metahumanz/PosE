import Foundation
import SwiftData

struct MonitoringSessionSaveOutcome: Equatable, Sendable {
    let saved: Bool
    let errorMessage: String?
}

/// 一次监测会话的 SwiftData 记录器：维护会话帧计数与已确认异常片段。
@MainActor
final class MonitoringSessionRecorder {
    private let context: ModelContext
    private let saveHandler: (ModelContext) throws -> Void
    let sessionStartDate: Date
    private(set) var session: MonitoringSessionRecord?
    private(set) var lastSaveError: String?
    private var activeEpisode: PostureEpisodeRecord?
    private var lastFrameTimestamp: TimeInterval?
    private var isMonitoringPaused = false

    init(
        context: ModelContext,
        sessionStartDate: Date = .now,
        saveHandler: @escaping (ModelContext) throws -> Void = { try $0.save() }
    ) {
        self.context = context
        self.sessionStartDate = sessionStartDate
        self.saveHandler = saveHandler
    }

    func start(source: PoseSourceKind) {
        let record = MonitoringSessionRecord(startedAt: sessionStartDate, source: source)
        context.insert(record)
        session = record
        _ = save()
    }

    /// 校准期间暂停监测计时：不累计任何状态时长，恢复后第一帧重新建立时间基准。
    func pauseMonitoring() {
        isMonitoringPaused = true
        lastFrameTimestamp = nil
    }

    func resumeMonitoring() {
        isMonitoringPaused = false
        lastFrameTimestamp = nil
    }

    /// 按帧时间戳累积各状态的实际持续时间（秒），不依赖固定帧率。
    func recordFrame(state: PostureMonitorState, timestamp: TimeInterval) {
        guard let session, !isMonitoringPaused else { return }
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
        _ = save()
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
        _ = save()
    }

    @discardableResult
    func finish(at date: Date = .now) -> MonitoringSessionSaveOutcome {
        guard let session else {
            return MonitoringSessionSaveOutcome(saved: false, errorMessage: "没有可保存的监测会话")
        }
        session.endedAt = date
        if let activeEpisode {
            activeEpisode.endedAt = date
            self.activeEpisode = nil
        }
        if save() {
            return MonitoringSessionSaveOutcome(saved: true, errorMessage: nil)
        }
        return MonitoringSessionSaveOutcome(saved: false, errorMessage: lastSaveError ?? "未知持久化错误")
    }

    @discardableResult
    private func save() -> Bool {
        do {
            try saveHandler(context)
            lastSaveError = nil
            return true
        } catch {
            lastSaveError = error.localizedDescription
            return false
        }
    }
}
