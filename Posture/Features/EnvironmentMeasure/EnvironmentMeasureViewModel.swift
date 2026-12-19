import ARKit
import Foundation
import Observation
import SwiftData
import simd

@MainActor
@Observable
final class EnvironmentMeasureViewModel {
    enum MeasureMode: String, CaseIterable, Identifiable {
        case simulated
        case ar

        var id: String { rawValue }

        var title: String {
            switch self {
            case .simulated: "模拟空间"
            case .ar: "AR 测量"
            }
        }

        var sourceKind: MeasureSourceKind {
            switch self {
            case .simulated: .simulated
            case .ar: .ar
            }
        }
    }

    static var defaultMode: MeasureMode {
        #if targetEnvironment(simulator)
        .simulated
        #else
        ARWorldTrackingConfiguration.isSupported ? .ar : .simulated
        #endif
    }

    private(set) var mode: MeasureMode = EnvironmentMeasureViewModel.defaultMode
    private(set) var session = MeasurementSessionState()
    private(set) var trackingStateText = "正在启动 AR 会话…"
    private(set) var isSaved = false
    private(set) var savedMessage: String?
    var errorMessage: String?

    var arSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    var selectedItem: MeasureItem? { session.item }
    var points: [SIMD3<Float>] { session.points }
    var outcome: MeasurementOutcome? { session.outcome }

    func setMode(_ newMode: MeasureMode) {
        guard newMode != mode else { return }
        mode = newMode
        session.cancel()
        resetTransientState()
        trackingStateText = newMode == .ar ? "正在启动 AR 会话…" : ""
    }

    func selectItem(_ item: MeasureItem) {
        session.select(item)
        resetTransientState()
    }

    func addPoint(_ point: SIMD3<Float>) {
        guard session.item != nil else {
            errorMessage = "请先选择要测量的项目"
            return
        }
        errorMessage = nil
        let wasComplete = session.isComplete
        let outcome = session.addPoint(point)
        if wasComplete || outcome != nil {
            isSaved = false
            savedMessage = nil
        }
    }

    func retry() {
        session.retry()
        resetTransientState()
    }

    func cancel() {
        session.cancel()
        resetTransientState()
    }

    func updateTrackingState(_ text: String) {
        trackingStateText = text
    }

    func save(modelContext: ModelContext, settings: AppSettings = .shared) {
        guard let outcome = session.outcome, !isSaved else { return }
        let record = MeasurementRecord(outcome: outcome, source: mode.sourceKind)
        modelContext.insert(record)
        do {
            try modelContext.save()
            isSaved = true
            savedMessage = "已保存测量记录"
            errorMessage = nil
            if let value = outcome.valueMeters {
                settings.recordMeasurement(value, source: mode.sourceKind)
            }
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }

    private func resetTransientState() {
        isSaved = false
        savedMessage = nil
        errorMessage = nil
    }
}
