import Foundation
import SwiftData

/// App 与 App Intents 共享的 SwiftData 容器，复用同一份本机存储，不另外维护业务状态。
enum PostureStore {
    static let shared: ModelContainer = {
        do {
            return try ModelContainer(
                for: MonitoringSessionRecord.self,
                PostureEpisodeRecord.self,
                MeasurementRecord.self
            )
        } catch {
            fatalError("无法创建本机 SwiftData 容器：\(error)")
        }
    }()
}
