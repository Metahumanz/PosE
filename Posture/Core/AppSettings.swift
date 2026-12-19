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

    var reminderPhraseStyle: ReminderStyle {
        didSet {
            SharedDefaults.reminderPhraseStyle = reminderPhraseStyle
        }
    }

    var analysisModelSource: AnalysisModelSource {
        didSet {
            SharedDefaults.analysisModelSource = analysisModelSource
        }
    }

    var cloudBaseURL: String {
        didSet {
            SharedDefaults.cloudBaseURL = cloudBaseURL
        }
    }

    var cloudModel: String {
        didSet {
            SharedDefaults.cloudModel = cloudModel
        }
    }

    /// 仅保存在本机钥匙串；修改后立即写入 Keychain，不进入 UserDefaults。
    var cloudAPIKey: String {
        didSet {
            guard cloudAPIKey != oldValue else { return }
            KeychainStore.cloudAPIKey = cloudAPIKey
        }
    }

    private(set) var calibration: PostureCalibration
    private(set) var latestSnapshot: PostureSnapshot?
    private(set) var latestMeasurementMeters: Double?

    private init() {
        reminderIntervalMinutes = SharedDefaults.reminderIntervalMinutes
        voiceReminderEnabled = SharedDefaults.voiceReminderEnabled
        reminderPhraseStyle = SharedDefaults.reminderPhraseStyle
        analysisModelSource = SharedDefaults.analysisModelSource
        cloudBaseURL = SharedDefaults.cloudBaseURL
        cloudModel = SharedDefaults.cloudModel
        cloudAPIKey = KeychainStore.cloudAPIKey
        calibration = SharedDefaults.calibration ?? .uncalibrated
        latestSnapshot = SharedDefaults.latestSnapshot
        latestMeasurementMeters = SharedDefaults.latestMeasurementMeters
    }

    var cloudConfig: CloudModelConfig {
        CloudModelConfig(baseURL: cloudBaseURL, model: cloudModel, apiKey: cloudAPIKey)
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
