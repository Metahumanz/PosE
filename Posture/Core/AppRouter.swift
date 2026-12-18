import Observation

@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    enum Tab: Hashable {
        case monitor
        case measure
        case analysis
        case settings
    }

    var selectedTab: Tab = .monitor

    private init() {}
}
