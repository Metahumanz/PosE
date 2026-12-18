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

    var voiceReminderEnabled: Bool {
        didSet {
            SharedDefaults.voiceReminderEnabled = voiceReminderEnabled
        }
    }

    private(set) var calibration: PostureCalibration
    private(set) var latestSnapshot: PostureSnapshot?
    private(set) var latestMeasurementMeters: Double?

    private init() {
        reminderIntervalMinutes = SharedDefaults.reminderIntervalMinutes
        voiceReminderEnabled = SharedDefaults.voiceReminderEnabled
        calibration = SharedDefaults.calibration ?? .uncalibrated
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

    func setCalibration(_ newValue: PostureCalibration) {
        calibration = newValue
        SharedDefaults.calibration = newValue
    }

    func clearCalibration() {
        calibration = .uncalibrated
        SharedDefaults.calibration = nil
    }
}
