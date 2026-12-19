import Foundation

struct PostureSnapshot: Codable, Sendable, Equatable {
    var date: Date
    var state: PostureMonitorState
    var jointCount: Int
    var trunkAngleDegrees: Double?
    var headForwardRatio: Double?
    /// 来源（可选新增字段）；旧快照解码为 nil，表示来源未知，不默认推定为真实。
    var sourceRawValue: String? = nil

    init(
        date: Date,
        state: PostureMonitorState,
        jointCount: Int,
        trunkAngleDegrees: Double?,
        headForwardRatio: Double?,
        source: PoseSourceKind? = nil
    ) {
        self.date = date
        self.state = state
        self.jointCount = jointCount
        self.trunkAngleDegrees = trunkAngleDegrees
        self.headForwardRatio = headForwardRatio
        self.sourceRawValue = source?.rawValue
    }

    var source: PoseSourceKind? {
        sourceRawValue.flatMap(PoseSourceKind.init(rawValue:))
    }

    /// 面向 Siri 等场景的来源说明；旧记录或无法识别来源时如实标注未知，不默认推定为真实。
    var sourceDescription: String {
        guard let source else {
            return "来源未知（旧记录未标记来源，不推定真实）"
        }
        switch source {
        case .camera:
            return "真实记录（摄像头监测）"
        case .demo, .sceneReplay:
            return "模拟记录（\(source.displayName)，非真实使用情况）"
        case .video, .image:
            return "未归类来源（\(source.displayName)）"
        }
    }
}
