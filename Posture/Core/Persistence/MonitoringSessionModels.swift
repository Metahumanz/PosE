import Foundation
import SwiftData

@Model
final class MonitoringSessionRecord {
    var startedAt: Date
    var endedAt: Date?
    var sourceRawValue: String
    var totalFrames: Int
    var standardFrames: Int
    var suspectFrames: Int
    var confirmedFrames: Int
    var noPersonFrames: Int
    var confirmedEpisodeCount: Int
    /// 各状态实际持续时间（秒），用于后续报告与统计计算
    var standardSeconds: TimeInterval = 0
    var suspectSeconds: TimeInterval = 0
    var confirmedSeconds: TimeInterval = 0
    var noPersonSeconds: TimeInterval = 0
    @Relationship(deleteRule: .cascade, inverse: \PostureEpisodeRecord.session)
    var episodes: [PostureEpisodeRecord]

    init(startedAt: Date, source: PoseSourceKind) {
        self.startedAt = startedAt
        self.endedAt = nil
        self.sourceRawValue = source.rawValue
        self.totalFrames = 0
        self.standardFrames = 0
        self.suspectFrames = 0
        self.confirmedFrames = 0
        self.noPersonFrames = 0
        self.confirmedEpisodeCount = 0
        self.episodes = []
    }

    var source: PoseSourceKind {
        PoseSourceKind(rawValue: sourceRawValue) ?? .demo
    }

    var duration: TimeInterval {
        (endedAt ?? startedAt).timeIntervalSince(startedAt)
    }

    var sortedEpisodes: [PostureEpisodeRecord] {
        episodes.sorted { $0.startedAt < $1.startedAt }
    }
}

@Model
final class PostureEpisodeRecord {
    var postureClassRawValue: String
    var startedAt: Date
    var confirmedAt: Date
    var endedAt: Date?
    var peakAngleDegrees: Double?
    /// 颈部前倾峰值（头前倾比）；新增字段可选，旧记录迁移后为 nil。
    var peakHeadForwardRatio: Double?
    var session: MonitoringSessionRecord?

    init(
        postureClass: PostureClass,
        startedAt: Date,
        confirmedAt: Date,
        endedAt: Date? = nil,
        peakAngleDegrees: Double? = nil,
        peakHeadForwardRatio: Double? = nil
    ) {
        self.postureClassRawValue = postureClass.rawValue
        self.startedAt = startedAt
        self.confirmedAt = confirmedAt
        self.endedAt = endedAt
        self.peakAngleDegrees = peakAngleDegrees
        self.peakHeadForwardRatio = peakHeadForwardRatio
    }

    var postureClass: PostureClass {
        PostureClass(rawValue: postureClassRawValue) ?? .trunkLean
    }

    var duration: TimeInterval {
        (endedAt ?? confirmedAt).timeIntervalSince(startedAt)
    }

    /// 历史列表的峰值摘要：颈部前倾用头前倾比，躯干倾斜用角度；缺少对应指标时如实显示无数据。
    var peakSummaryText: String {
        switch postureClass {
        case .forwardHead:
            guard let ratio = peakHeadForwardRatio else { return "峰值 无数据" }
            return String(format: "头前倾比峰值 %.2f", ratio)
        case .trunkLean:
            guard let angle = peakAngleDegrees else { return "峰值 无数据" }
            return String(format: "峰值 %.0f°", angle)
        case .standard:
            return "峰值 无数据"
        }
    }
}
