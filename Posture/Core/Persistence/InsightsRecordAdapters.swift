import Foundation

@MainActor
extension MonitoringSessionRecord {
    /// 仅摄像头会话计入真实记录；场景回放与合成骨架计入模拟记录，不与真实使用混算；视频/图片不参与统计。
    var statInput: SessionStatInput? {
        guard let origin = RecordOrigin(poseSource: source) else { return nil }
        return SessionStatInput(
            startedAt: startedAt,
            origin: origin,
            standardSeconds: standardSeconds,
            suspectSeconds: suspectSeconds,
            confirmedSeconds: confirmedSeconds,
            noPersonSeconds: noPersonSeconds,
            reminderCount: confirmedEpisodeCount
        )
    }
}

@MainActor
extension MeasurementRecord {
    /// 仅 AR 测量计入真实记录，模拟空间计入模拟记录；不携带世界坐标参与趋势比较。
    var statInput: MeasurementStatInput? {
        guard let origin = RecordOrigin(measureSource: source) else { return nil }
        return MeasurementStatInput(
            item: item,
            valueMeters: valueMeters,
            createdAt: createdAt,
            origin: origin
        )
    }
}
