import CoreMedia
import CoreVideo
import Foundation

/// 姿态帧输入源抽象：摄像头、演示数据源等只需产出 PoseFrame。
@MainActor
protocol PoseFrameSource: AnyObject {
    var kind: PoseSourceKind { get }
    var onFrame: ((PoseFrame) -> Void)? { get set }
    func start() async
    func stop()
}
