import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("监测", systemImage: "camera.viewfinder", value: AppRouter.Tab.monitor) {
                PostureMonitorScreen()
            }
            Tab("测量", systemImage: "ruler", value: AppRouter.Tab.measure) {
                EnvironmentMeasureScreen()
            }
            Tab("分析", systemImage: "sparkles", value: AppRouter.Tab.analysis) {
                AIAnalysisScreen()
            }
            Tab("设置", systemImage: "gearshape", value: AppRouter.Tab.settings) {
                SettingsScreen()
            }
        }
    }
}

#Preview {
    RootView()
        .environment(AppRouter.shared)
        .environment(AppSettings.shared)
        .modelContainer(
            for: [MonitoringSessionRecord.self, PostureEpisodeRecord.self, MeasurementRecord.self],
            inMemory: true
        )
}
