import Foundation

struct CalibrationProgress: Equatable, Sendable {
    let collectedFrames: Int
    let requiredFrames: Int
    let rejectedFrames: Int

    var fraction: Double {
        guard requiredFrames > 0 else { return 1 }
        return min(Double(collectedFrames) / Double(requiredFrames), 1)
    }

    var isComplete: Bool { collectedFrames >= requiredFrames }
}

/// 采集连续有效帧的躯干角与颈部前倾比例，取中位数作为个人基准。
/// 头颈与躯干各自独立累计样本：髋部遮挡时仍可只采集头颈样本完成头颈校准。
struct CalibrationCollector: Sendable {
    let requiredFrames: Int
    private(set) var trunkSamples: [Double] = []
    private(set) var headSamples: [Double] = []
    private(set) var rejectedFrames = 0

    init(requiredFrames: Int = 20) {
        self.requiredFrames = max(requiredFrames, 1)
    }

    var progress: CalibrationProgress {
        CalibrationProgress(
            collectedFrames: min(max(trunkSamples.count, headSamples.count), requiredFrames),
            requiredFrames: requiredFrames,
            rejectedFrames: rejectedFrames
        )
    }

    /// 任一有效指标累计满样本即可完成（完整人体时两项同步累计，部分可见时仅累计可用指标）。
    var isComplete: Bool {
        trunkSamples.count >= requiredFrames || headSamples.count >= requiredFrames
    }

    /// 至少得到一项指标时接受该帧，并分别维护连续样本：某指标缺失时仅重置该指标，不破坏另一仍有效指标的连续采样；两项均不可计算时拒绝并重置两项连续性。
    @discardableResult
    mutating func add(_ metrics: PostureMetrics) -> Bool {
        let trunk = metrics.trunkLeanDegrees
        let head = metrics.headForwardRatio
        guard trunk != nil || head != nil else {
            rejectedFrames += 1
            trunkSamples.removeAll()
            headSamples.removeAll()
            return false
        }
        if let trunk {
            trunkSamples.append(trunk)
        } else {
            trunkSamples.removeAll()
        }
        if let head {
            headSamples.append(head)
        } else {
            headSamples.removeAll()
        }
        return true
    }

    /// 仅为样本达到 requiredFrames 的指标写入中位数基准；未采满的指标保持 nil，后续使用默认阈值。
    func makeCalibration(now: Date = Date()) -> PostureCalibration? {
        guard isComplete else { return nil }
        let trunkBaseline = trunkSamples.count >= requiredFrames ? Self.median(trunkSamples) : nil
        let headBaseline = headSamples.count >= requiredFrames ? Self.median(headSamples) : nil
        guard trunkBaseline != nil || headBaseline != nil else { return nil }
        return PostureCalibration(
            baselineTrunkLeanDegrees: trunkBaseline,
            baselineHeadForwardRatio: headBaseline,
            calibratedAt: now,
            sampleCount: max(trunkSamples.count, headSamples.count)
        )
    }

    mutating func reset() {
        trunkSamples.removeAll()
        headSamples.removeAll()
        rejectedFrames = 0
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let count = sorted.count
        guard count > 0 else { return 0 }
        if count % 2 == 0 {
            return (sorted[count / 2 - 1] + sorted[count / 2]) / 2
        }
        return sorted[count / 2]
    }
}
