import Foundation
import QuartzCore

/// 模拟器/演示用数据源：按固定 10 fps 产生可重复的模拟关键点序列。
@MainActor
final class DemoPoseFrameSource: PoseFrameSource {
    let kind: PoseSourceKind = .demo
    var onFrame: ((PoseFrame) -> Void)?
    var scenario: DemoScenario = .auto

    private var task: Task<Void, Never>?
    private var startTime: CFTimeInterval = 0
    private var tick = 0
    private let interval: Duration = .milliseconds(100)

    func start() async {
        guard task == nil else { return }
        startTime = CACurrentMediaTime()
        tick = 0
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                self.emit()
                try? await Task.sleep(for: self.interval)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func emit() {
        let elapsed = CACurrentMediaTime() - startTime
        let frame = DemoPoseFactory.frame(scenario: scenario, elapsed: elapsed, tick: tick)
        tick += 1
        onFrame?(frame)
    }
}
