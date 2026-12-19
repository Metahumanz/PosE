import SwiftData
import SwiftUI

@main
struct PostureApp: App {
    @State private var router = AppRouter.shared
    @State private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(settings)
        }
        .modelContainer(for: [MonitoringSessionRecord.self, PostureEpisodeRecord.self, MeasurementRecord.self])
    }
}
