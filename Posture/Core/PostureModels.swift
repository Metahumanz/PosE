import Foundation

struct PostureSnapshot: Codable, Sendable, Equatable {
    var date: Date
    var state: PostureMonitorState
    var jointCount: Int
    var trunkAngleDegrees: Double?
    var headForwardRatio: Double?
}
