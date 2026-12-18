import Foundation

enum PostureState: String, Codable, Sendable {
    case noPerson
    case detecting
    case good
    case leaning

    var displayName: String {
        switch self {
        case .noPerson: "未检测到人体"
        case .detecting: "检测中"
        case .good: "姿态良好"
        case .leaning: "躯干倾斜"
        }
    }
}

struct PostureSnapshot: Codable, Sendable, Equatable {
    var date: Date
    var state: PostureState
    var jointCount: Int
    var trunkAngleDegrees: Double?
}
