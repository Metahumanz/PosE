import CoreGraphics
import Foundation
import simd

enum MeasureSourceKind: String, Codable, CaseIterable, Sendable {
    case ar
    case simulated

    var displayName: String {
        switch self {
        case .ar: "AR 测量"
        case .simulated: "照片模拟空间（模拟测点）"
        }
    }

    var shortDisplayName: String {
        switch self {
        case .ar: "AR 测量"
        case .simulated: "照片模拟空间"
        }
    }
}

enum MeasureAxis: String, Codable, Sendable {
    case none
    case vertical
    case horizontal
}

/// 用户手动选择的测量项目；不依赖家具目标检测模型。
enum MeasureItem: String, Codable, CaseIterable, Identifiable, Sendable {
    case groundReference
    case deskHeight
    case chairHeight
    case monitorHeightFromDesk
    case sittingToMonitorDistance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .groundReference: "地面基准点"
        case .deskHeight: "桌面高度"
        case .chairHeight: "座椅高度"
        case .monitorHeightFromDesk: "显示器相对桌面高度"
        case .sittingToMonitorDistance: "坐姿位置到显示器水平距离"
        }
    }

    var icon: String {
        switch self {
        case .groundReference: "arrow.down.to.line"
        case .deskHeight: "table.furniture"
        case .chairHeight: "chair.lounge"
        case .monitorHeightFromDesk: "display"
        case .sittingToMonitorDistance: "figure.seated.side"
        }
    }

    var instruction: String {
        switch self {
        case .groundReference:
            "点击地面上的一个点，作为高度测量的地面基准"
        case .deskHeight:
            "先点击地面基准点，再点击桌面上表面，计算竖直高度"
        case .chairHeight:
            "先点击地面基准点，再点击座椅表面，计算竖直高度"
        case .monitorHeightFromDesk:
            "先点击桌面上表面，再点击显示器底部或屏幕参考点，计算相对桌面的竖直高度"
        case .sittingToMonitorDistance:
            "先点击坐姿观察位置（如眼位/座位），再点击显示器参考点，计算水平距离"
        }
    }

    var requiredPoints: Int {
        self == .groundReference ? 1 : 2
    }

    var axis: MeasureAxis {
        switch self {
        case .groundReference: .none
        case .deskHeight, .chairHeight, .monitorHeightFromDesk: .vertical
        case .sittingToMonitorDistance: .horizontal
        }
    }

    /// 面向用户的可读点位说明（不暴露世界坐标）。
    var pointPathLabel: String {
        switch self {
        case .groundReference: "地面基准点"
        case .deskHeight: "地面 → 桌面"
        case .chairHeight: "地面 → 椅面"
        case .monitorHeightFromDesk: "桌面 → 显示器"
        case .sittingToMonitorDistance: "坐姿位置 → 显示器"
        }
    }
}

/// 共享测量计算：ARKit 与模拟数据源使用同一套计算规则。
enum MeasurementCalculator {
    /// - Returns: 高度为竖直方向差值绝对值；水平距离为水平面（X/Z）距离；地面基准点返回 nil。
    static func value(for item: MeasureItem, from start: SIMD3<Float>, to end: SIMD3<Float>) -> Double? {
        switch item.axis {
        case .none:
            return nil
        case .vertical:
            return Double(abs(end.y - start.y))
        case .horizontal:
            let dx = end.x - start.x
            let dz = end.z - start.z
            return Double((dx * dx + dz * dz).squareRoot())
        }
    }

    static func formattedCentimeters(_ meters: Double?) -> String {
        guard let meters else { return "—" }
        return String(format: "%.1f 厘米", meters * 100)
    }
}

struct MeasurementOutcome: Equatable, Sendable {
    let item: MeasureItem
    let start: SIMD3<Float>
    let end: SIMD3<Float>?
    let valueMeters: Double?
}

/// 单次测量流程状态：选择项目 → 依次点选 → 得到结果；支持重测、取消、完成后再次点击从新起点开始。
struct MeasurementSessionState: Equatable, Sendable {
    private(set) var item: MeasureItem?
    private(set) var points: [SIMD3<Float>] = []
    private(set) var outcome: MeasurementOutcome?

    var requiredPoints: Int { item?.requiredPoints ?? 0 }
    var isComplete: Bool { outcome != nil }
    var canRetry: Bool { item != nil && (!points.isEmpty || outcome != nil) }

    mutating func select(_ newItem: MeasureItem) {
        item = newItem
        points = []
        outcome = nil
    }

    mutating func retry() {
        guard item != nil else { return }
        points = []
        outcome = nil
    }

    mutating func cancel() {
        item = nil
        points = []
        outcome = nil
    }

    /// 已有结果时再次点击，先清除旧结果再从新点开始测量。
    @discardableResult
    mutating func addPoint(_ point: SIMD3<Float>) -> MeasurementOutcome? {
        guard let item else { return nil }
        if outcome != nil {
            retry()
        }
        points.append(point)
        guard points.count >= item.requiredPoints else { return nil }
        let start = points[0]
        let end: SIMD3<Float>? = item.requiredPoints == 2 ? points[1] : nil
        let value = end.flatMap { MeasurementCalculator.value(for: item, from: start, to: $0) }
        let newOutcome = MeasurementOutcome(item: item, start: start, end: end, valueMeters: value)
        outcome = newOutcome
        return newOutcome
    }
}

/// 照片模拟空间中的一个可点选测点（米，Y 轴向上）；photoAnchor 为真实办公照片上的归一化位置（原点左上）。
struct SimulatedSpacePoint: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let position: SIMD3<Float>
    let photoAnchor: CGPoint
}

/// 明确标识的模拟测量数据源：真实办公环境照片 + 对应模拟三维测点，走通与 AR 相同的业务流程。
enum SimulatedSpace {
    static let ground = SimulatedSpacePoint(
        id: "ground", label: "地面",
        position: SIMD3<Float>(0.70, 0.0, 0.0),
        photoAnchor: CGPoint(x: 0.55, y: 0.88)
    )
    static let desk = SimulatedSpacePoint(
        id: "desk", label: "桌面",
        position: SIMD3<Float>(0.75, 0.74, 0.0),
        photoAnchor: CGPoint(x: 0.20, y: 0.49)
    )
    static let chair = SimulatedSpacePoint(
        id: "chair", label: "椅面",
        position: SIMD3<Float>(0.15, 0.45, 0.0),
        photoAnchor: CGPoint(x: 0.56, y: 0.70)
    )
    static let monitor = SimulatedSpacePoint(
        id: "monitor", label: "显示器",
        position: SIMD3<Float>(0.85, 1.05, 0.0),
        photoAnchor: CGPoint(x: 0.07, y: 0.36)
    )
    static let sitting = SimulatedSpacePoint(
        id: "sitting", label: "坐姿位置",
        position: SIMD3<Float>(0.10, 1.10, 0.0),
        photoAnchor: CGPoint(x: 0.55, y: 0.30)
    )

    static let points: [SimulatedSpacePoint] = [ground, desk, chair, monitor, sitting]
    static let photoAspect: CGFloat = 768.0 / 1024.0

    static func point(at position: SIMD3<Float>) -> SimulatedSpacePoint? {
        points.first { simd_distance($0.position, position) < 0.001 }
    }
}
