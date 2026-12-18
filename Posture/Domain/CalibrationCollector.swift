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
            collectedFrames: trunkSamples.count,
            requiredFrames: requiredFrames,
            rejectedFrames: rejectedFrames
        )
    }

    var isComplete: Bool { trunkSamples.count >= requiredFrames }

    /// 返回该帧是否被接受（需要同时得到躯干角与头部前倾比例）。
    @discardableResult
    mutating func add(_ metrics: PostureMetrics) -> Bool {
        guard let trunk = metrics.trunkLeanDegrees, let head = metrics.headForwardRatio else {
            rejectedFrames += 1
            return false
        }
        trunkSamples.append(trunk)
        headSamples.append(head)
        return true
    }

    func makeCalibration(now: Date = Date()) -> PostureCalibration? {
        guard isComplete, !trunkSamples.isEmpty, !headSamples.isEmpty else { return nil }
        return PostureCalibration(
            baselineTrunkLeanDegrees: Self.median(trunkSamples),
            baselineHeadForwardRatio: Self.median(headSamples),
            calibratedAt: now,
            sampleCount: trunkSamples.count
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
