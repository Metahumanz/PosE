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
    private(set) var latestMeasurementSourceRawValue: String?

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
        latestMeasurementSourceRawValue = SharedDefaults.latestMeasurementSourceRawValue
    }

    var cloudConfig: CloudModelConfig {
        CloudModelConfig(baseURL: cloudBaseURL, model: cloudModel, apiKey: cloudAPIKey)
    }

    func record(_ snapshot: PostureSnapshot) {
        latestSnapshot = snapshot
        SharedDefaults.latestSnapshot = snapshot
    }

    /// 用于隔离测试恢复快照，避免测试改写的快照污染既有本机状态。
    func restoreLatestSnapshot(_ snapshot: PostureSnapshot?) {
        latestSnapshot = snapshot
        SharedDefaults.latestSnapshot = snapshot
    }

    func recordMeasurement(_ meters: Double, source: MeasureSourceKind? = nil) {
        latestMeasurementMeters = meters
        latestMeasurementSourceRawValue = source?.rawValue
        SharedDefaults.latestMeasurementMeters = meters
        SharedDefaults.latestMeasurementSourceRawValue = source?.rawValue
    }

    var latestMeasurementSource: MeasureSourceKind? {
        latestMeasurementSourceRawValue.flatMap(MeasureSourceKind.init(rawValue:))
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
