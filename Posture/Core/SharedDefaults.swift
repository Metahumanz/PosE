import Foundation

/// 视图与 App Intent 共享的轻量本地存储（仅保存在本机 UserDefaults）。
enum SharedDefaults {
    private enum Key {
        static let reminderIntervalMinutes = "posture.reminderIntervalMinutes"
        static let voiceReminderEnabled = "posture.voiceReminderEnabled"
        static let latestSnapshot = "posture.latestSnapshot"
        static let latestMeasurementMeters = "posture.latestMeasurementMeters"
        static let latestMeasurementSourceRawValue = "posture.latestMeasurementSource"
        static let calibration = "posture.calibration"
        static let calibrationContextID = "posture.calibrationContextID"
        static let reminderPhraseStyle = "posture.reminderPhraseStyle"
        static let analysisModelSource = "posture.analysisModelSource"
        static let cloudBaseURL = "posture.cloudBaseURL"
        static let cloudModel = "posture.cloudModel"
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

    /// 最近测距来源；旧版本可能只有数值没有来源，缺失时如实视为来源未知。
    static var latestMeasurementSourceRawValue: String? {
        get {
            defaults.string(forKey: Key.latestMeasurementSourceRawValue)
        }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Key.latestMeasurementSourceRawValue)
            } else {
                defaults.removeObject(forKey: Key.latestMeasurementSourceRawValue)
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

    /// 当前校准所属的输入上下文（具体场景 / 合成骨架 / 摄像头），用于防止跨人物或机位复用校准结果。
    static var calibrationContextID: String? {
        get { defaults.string(forKey: Key.calibrationContextID) }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Key.calibrationContextID)
            } else {
                defaults.removeObject(forKey: Key.calibrationContextID)
            }
        }
    }

    static var reminderPhraseStyle: ReminderStyle {
        get {
            guard let raw = defaults.string(forKey: Key.reminderPhraseStyle),
                  let style = ReminderStyle(rawValue: raw) else {
                return .gentle
            }
            return style
        }
        set {
            defaults.set(newValue.rawValue, forKey: Key.reminderPhraseStyle)
        }
    }

    static var analysisModelSource: AnalysisModelSource {
        get {
            guard let raw = defaults.string(forKey: Key.analysisModelSource),
                  let source = AnalysisModelSource(rawValue: raw) else {
                return .local
            }
            return source
        }
        set {
            defaults.set(newValue.rawValue, forKey: Key.analysisModelSource)
        }
    }

    static var cloudBaseURL: String {
        get { defaults.string(forKey: Key.cloudBaseURL) ?? "" }
        set { defaults.set(newValue, forKey: Key.cloudBaseURL) }
    }

    static var cloudModel: String {
        get { defaults.string(forKey: Key.cloudModel) ?? "" }
        set { defaults.set(newValue, forKey: Key.cloudModel) }
    }
}
