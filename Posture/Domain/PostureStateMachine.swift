import Foundation

enum PostureMonitorState: Equatable, Sendable {
    case noPerson
    case detecting
    case normal
    /// 仅一个维度可评估且结果正常；显示时明确标注另一维度“未评估”，不当作全身姿态良好。
    case partialNormal(PostureEvaluationScope)
    case suspect(PostureClass)
    case confirmed(PostureClass)

    var displayName: String {
        switch self {
        case .noPerson: "未检测到人体"
        case .detecting: "检测中"
        case .normal: "姿态良好"
        case .partialNormal(.headOnly): "头颈姿态良好 · 躯干未评估"
        case .partialNormal(.trunkOnly): "躯干姿态良好 · 头颈未评估"
        case .partialNormal(.full): "姿态良好"
        case .suspect(let postureClass): "\(postureClass.displayName)（疑似）"
        case .confirmed(let postureClass): "\(postureClass.displayName)（确认异常）"
        }
    }

    var abnormalClass: PostureClass? {
        switch self {
        case .suspect(let postureClass), .confirmed(let postureClass): postureClass
        default: nil
        }
    }

    var isConfirmedAbnormal: Bool {
        if case .confirmed = self { return true }
        return false
    }
}

extension PostureMonitorState: Codable {}

/// 已确认（或已结束）的异常片段，时间均为相对数据源起点的秒数。
struct AbnormalEpisodeInfo: Equatable, Sendable {
    let postureClass: PostureClass
    let startedAt: TimeInterval
    let confirmedAt: TimeInterval
    let endedAt: TimeInterval?
    /// 躯干倾斜峰值（度）；颈部前倾片段不以此作为峰值依据。
    let peakAngleDegrees: Double?
    /// 颈部前倾峰值（头前倾比）；旧记录可能为空。
    let peakHeadForwardRatio: Double?

    init(
        postureClass: PostureClass,
        startedAt: TimeInterval,
        confirmedAt: TimeInterval,
        endedAt: TimeInterval? = nil,
        peakAngleDegrees: Double? = nil,
        peakHeadForwardRatio: Double? = nil
    ) {
        self.postureClass = postureClass
        self.startedAt = startedAt
        self.confirmedAt = confirmedAt
        self.endedAt = endedAt
        self.peakAngleDegrees = peakAngleDegrees
        self.peakHeadForwardRatio = peakHeadForwardRatio
    }
}

enum PostureEvent: Equatable, Sendable {
    /// 异常首次达到确认阈值（播报提醒 + 持久化）
    case confirmed(AbnormalEpisodeInfo)
    /// 已确认异常经连续正常达到恢复阈值真正恢复（正向反馈 + 持久化收尾）
    case recovered(AbnormalEpisodeInfo)
    /// 已确认异常因无人、指标丢失、异常类别切换或开始校准而收尾（仅持久化收尾，不视为恢复，不播报恢复语音）
    case episodeEnded(AbnormalEpisodeInfo)
}

struct StateMachineStep: Equatable, Sendable {
    let state: PostureMonitorState
    let events: [PostureEvent]
}

/// 基于持续时间的姿态去抖状态机：
/// 连续异常达到 suspectDuration 进入疑似，达到 confirmDuration 确认并仅触发一次事件；
/// 已确认后需连续正常达到 recoveryDuration 才恢复并触发一次 recovered 事件。
struct PostureStateMachine: Sendable {
    let thresholds: PostureThresholds

    private(set) var state: PostureMonitorState = .noPerson

    private var activeClass: PostureClass?
    private var episodeStart: TimeInterval?
    private var confirmedAt: TimeInterval?
    private var peakAngle: Double?
    private var peakHeadForwardRatio: Double?
    private var normalRunStart: TimeInterval?

    init(thresholds: PostureThresholds = .default) {
        self.thresholds = thresholds
    }

    mutating func reset() {
        state = .noPerson
        activeClass = nil
        episodeStart = nil
        confirmedAt = nil
        peakAngle = nil
        peakHeadForwardRatio = nil
        normalRunStart = nil
    }

    /// 外部流程（如开始校准）打断当前异常：已确认片段正常收尾但不视为恢复；未确认片段直接清除。
    mutating func endActiveEpisode(at time: TimeInterval) -> PostureEvent? {
        let event = finishEpisode(endedAt: time).map { PostureEvent.episodeEnded($0) }
        clearEpisode()
        return event
    }

    mutating func step(_ classification: PostureClassification, at time: TimeInterval) -> StateMachineStep {
        var events: [PostureEvent] = []

        switch classification {
        case .noPerson:
            if let ended = finishEpisode(endedAt: time) {
                events.append(.episodeEnded(ended))
            }
            clearEpisode()
            state = .noPerson

        case .insufficientData:
            if let ended = finishEpisode(endedAt: time) {
                events.append(.episodeEnded(ended))
            }
            clearEpisode()
            state = .detecting

        case .posture(let postureClass, let metrics):
            if postureClass == .standard {
                let target = standardState(for: metrics)
                // 当前已确认异常所依赖的指标消失时，无法继续评估该异常，按原数据不足语义收尾。
                if let activeClass, !metrics.evaluates(activeClass) {
                    if let ended = finishEpisode(endedAt: time) {
                        events.append(.episodeEnded(ended))
                    }
                    clearEpisode()
                    state = target
                } else {
                    events.append(contentsOf: handleStandard(state: target, at: time))
                }
            } else {
                events.append(contentsOf: handleAbnormal(postureClass, metrics: metrics, at: time))
            }
        }

        return StateMachineStep(state: state, events: events)
    }

    /// 局部可见且正常时使用 partialNormal，保留未评估维度；完整人体保持原有 normal。
    private func standardState(for metrics: PostureMetrics) -> PostureMonitorState {
        switch metrics.evaluationScope {
        case .headOnly: .partialNormal(.headOnly)
        case .trunkOnly: .partialNormal(.trunkOnly)
        case .full, nil: .normal
        }
    }

    private mutating func handleStandard(state target: PostureMonitorState, at time: TimeInterval) -> [PostureEvent] {
        guard activeClass != nil else {
            self.state = target
            return []
        }

        if confirmedAt != nil {
            if normalRunStart == nil {
                normalRunStart = time
            }
            if let normalStart = normalRunStart, time - normalStart >= thresholds.recoveryDuration {
                var events: [PostureEvent] = []
                if let ended = finishEpisode(endedAt: normalStart) {
                    events.append(.recovered(ended))
                }
                clearEpisode()
                self.state = target
                return events
            }
            if let activeClass {
                self.state = .confirmed(activeClass)
            }
            return []
        }

        // 尚未确认：正常帧直接取消疑似片段
        clearEpisode()
        self.state = target
        return []
    }

    private mutating func handleAbnormal(
        _ postureClass: PostureClass,
        metrics: PostureMetrics,
        at time: TimeInterval
    ) -> [PostureEvent] {
        normalRunStart = nil
        let angle = metrics.trunkLeanDegrees
        let headRatio = metrics.headForwardRatio

        if activeClass == postureClass, let start = episodeStart {
            updatePeaks(angle: angle, headRatio: headRatio)
            let duration = time - start
            if confirmedAt != nil {
                state = .confirmed(postureClass)
                return []
            }
            if duration >= thresholds.confirmDuration {
                confirmedAt = time
                let episode = AbnormalEpisodeInfo(
                    postureClass: postureClass,
                    startedAt: start,
                    confirmedAt: time,
                    endedAt: nil,
                    peakAngleDegrees: peakAngle,
                    peakHeadForwardRatio: peakHeadForwardRatio
                )
                state = .confirmed(postureClass)
                return [.confirmed(episode)]
            }
            state = duration >= thresholds.suspectDuration ? .suspect(postureClass) : standardState(for: metrics)
            return []
        }

        // 首次异常或异常类别切换：如已有已确认片段先收尾，类别切换不属于恢复。
        var events: [PostureEvent] = []
        if activeClass != nil, let ended = finishEpisode(endedAt: time) {
            events.append(.episodeEnded(ended))
        }
        activeClass = postureClass
        episodeStart = time
        confirmedAt = nil
        peakAngle = angle
        peakHeadForwardRatio = headRatio
        normalRunStart = nil
        state = thresholds.suspectDuration <= 0 ? .suspect(postureClass) : standardState(for: metrics)
        return events
    }

    private mutating func updatePeaks(angle: Double?, headRatio: Double?) {
        if let angle {
            peakAngle = max(peakAngle ?? angle, angle)
        }
        if let headRatio {
            peakHeadForwardRatio = max(peakHeadForwardRatio ?? headRatio, headRatio)
        }
    }

    private func finishEpisode(endedAt: TimeInterval) -> AbnormalEpisodeInfo? {
        guard let activeClass, let episodeStart, let confirmedAt else { return nil }
        return AbnormalEpisodeInfo(
            postureClass: activeClass,
            startedAt: episodeStart,
            confirmedAt: confirmedAt,
            endedAt: endedAt,
            peakAngleDegrees: peakAngle,
            peakHeadForwardRatio: peakHeadForwardRatio
        )
    }

    private mutating func clearEpisode() {
        activeClass = nil
        episodeStart = nil
        confirmedAt = nil
        peakAngle = nil
        peakHeadForwardRatio = nil
        normalRunStart = nil
    }
}

private extension PostureMetrics {
    /// 当前指标是否足以继续评估指定姿态类别。
    func evaluates(_ postureClass: PostureClass) -> Bool {
        switch postureClass {
        case .forwardHead: hasHeadMetric
        case .trunkLean: hasTrunkMetric
        case .standard: true
        }
    }
}
