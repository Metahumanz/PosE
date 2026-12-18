import Foundation
import Observation

@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()

    var reminderIntervalMinutes: Int {
        didSet {
            SharedDefaults.reminderIntervalMinutes = reminderIntervalMinutes
        }
    }

    private(set) var latestSnapshot: PostureSnapshot?
    private(set) var latestMeasurementMeters: Double?

    private init() {
        reminderIntervalMinutes = SharedDefaults.reminderIntervalMinutes
        latestSnapshot = SharedDefaults.latestSnapshot
        latestMeasurementMeters = SharedDefaults.latestMeasurementMeters
    }

    func record(_ snapshot: PostureSnapshot) {
        latestSnapshot = snapshot
        SharedDefaults.latestSnapshot = snapshot
    }

    func recordMeasurement(_ meters: Double) {
        latestMeasurementMeters = meters
        SharedDefaults.latestMeasurementMeters = meters
    }
}
