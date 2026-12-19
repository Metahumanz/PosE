import Foundation
import SwiftData
import simd

/// 结构化环境测量记录，为历史查看与 Phase 3 智能分析提供数据。
@Model
final class MeasurementRecord {
    var itemRawValue: String
    var valueMeters: Double?
    var createdAt: Date
    var sourceRawValue: String
    var startX: Double
    var startY: Double
    var startZ: Double
    var endX: Double?
    var endY: Double?
    var endZ: Double?

    init(outcome: MeasurementOutcome, source: MeasureSourceKind, createdAt: Date = .now) {
        self.itemRawValue = outcome.item.rawValue
        self.valueMeters = outcome.valueMeters
        self.createdAt = createdAt
        self.sourceRawValue = source.rawValue
        self.startX = Double(outcome.start.x)
        self.startY = Double(outcome.start.y)
        self.startZ = Double(outcome.start.z)
        self.endX = outcome.end.map { Double($0.x) }
        self.endY = outcome.end.map { Double($0.y) }
        self.endZ = outcome.end.map { Double($0.z) }
    }

    var item: MeasureItem {
        MeasureItem(rawValue: itemRawValue) ?? .groundReference
    }

    var source: MeasureSourceKind {
        MeasureSourceKind(rawValue: sourceRawValue) ?? .simulated
    }

    var startPoint: SIMD3<Float> {
        SIMD3<Float>(Float(startX), Float(startY), Float(startZ))
    }

    var endPoint: SIMD3<Float>? {
        guard let endX, let endY, let endZ else { return nil }
        return SIMD3<Float>(Float(endX), Float(endY), Float(endZ))
    }

    var formattedValue: String {
        MeasurementCalculator.formattedCentimeters(valueMeters)
    }
}
