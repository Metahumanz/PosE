import Foundation

/// 视图与 App Intent 共享的轻量本地存储（仅保存在本机 UserDefaults）。
enum SharedDefaults {
    private enum Key {
        static let reminderIntervalMinutes = "posture.reminderIntervalMinutes"
        static let latestSnapshot = "posture.latestSnapshot"
        static let latestMeasurementMeters = "posture.latestMeasurementMeters"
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
}
