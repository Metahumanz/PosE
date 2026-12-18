import Foundation

/// 视图与 App Intent 共享的轻量本地存储（仅保存在本机 UserDefaults）。
enum SharedDefaults {
    private enum Key {
        static let reminderIntervalMinutes = "posture.reminderIntervalMinutes"
        static let voiceReminderEnabled = "posture.voiceReminderEnabled"
        static let latestSnapshot = "posture.latestSnapshot"
        static let latestMeasurementMeters = "posture.latestMeasurementMeters"
        static let calibration = "posture.calibration"
    }

    private static var defaults: UserDefaults { .standard }

    static var reminderIntervalMinutes: Int {
        get {
            let value = defaults.integer(forKey: Key.reminderIntervalMinutes)
            return value == 0 ? 30 : value
        }
        set {
            defaults.set(newValue, forKey: Key.reminderIntervalMinutes)
        }
    }

    static var voiceReminderEnabled: Bool {
        get {
            guard defaults.object(forKey: Key.voiceReminderEnabled) != nil else { return true }
            return defaults.bool(forKey: Key.voiceReminderEnabled)
        }
        set {
            defaults.set(newValue, forKey: Key.voiceReminderEnabled)
        }
    }

    static var latestSnapshot: PostureSnapshot? {
        get {
            guard let data = defaults.data(forKey: Key.latestSnapshot) else { return nil }
            return try? JSONDecoder().decode(PostureSnapshot.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.latestSnapshot)
            } else {
                defaults.removeObject(forKey: Key.latestSnapshot)
            }
        }
    }

    static var latestMeasurementMeters: Double? {
        get {
            defaults.object(forKey: Key.latestMeasurementMeters) as? Double
        }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Key.latestMeasurementMeters)
            } else {
                defaults.removeObject(forKey: Key.latestMeasurementMeters)
            }
        }
    }

    static var calibration: PostureCalibration? {
        get {
            guard let data = defaults.data(forKey: Key.calibration) else { return nil }
            return try? JSONDecoder().decode(PostureCalibration.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.calibration)
            } else {
                defaults.removeObject(forKey: Key.calibration)
            }
        }
    }
}
