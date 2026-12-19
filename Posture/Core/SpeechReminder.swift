import AVFoundation
import Foundation

/// 语音文案风格：温柔、严厉、幽默、简洁。
enum ReminderStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case gentle
    case strict
    case humorous
    case concise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gentle: "温柔"
        case .strict: "严厉"
        case .humorous: "幽默"
        case .concise: "简洁"
        }
    }

    var detail: String {
        switch self {
        case .gentle: "语气柔和、安抚式提醒"
        case .strict: "直接严肃、强调纠正"
        case .humorous: "轻松幽默、带点调侃"
        case .concise: "一句话、最短最直接"
        }
    }
}

enum PosturePhrases {
    static func reminder(for postureClass: PostureClass, style: ReminderStyle = .gentle) -> String {
        switch style {
        case .gentle:
            switch postureClass {
            case .forwardHead: "检测到颈部前倾，别着急，慢慢收一下下巴，让耳朵回到肩膀正上方。"
            case .trunkLean: "身体有点歪了，舒展一下背部，慢慢坐正就好。"
            case .standard: "坐姿标准，继续保持这个舒服的状态。"
            }
        case .strict:
            switch postureClass {
            case .forwardHead: "颈部前倾超标，立刻收下巴、抬头坐正！"
            case .trunkLean: "躯干倾斜明显，马上挺直背部坐正！"
            case .standard: "坐姿标准，保持住！"
            }
        case .humorous:
            switch postureClass {
            case .forwardHead: "脖子又偷偷往前探啦，快收回来，别让颈椎加班～"
            case .trunkLean: "嘿，身体快歪成问号了，快坐直一点！"
            case .standard: "坐姿在线，继续保持，颈椎给你点赞！"
            }
        case .concise:
            switch postureClass {
            case .forwardHead: "颈部前倾，收下巴。"
            case .trunkLean: "躯干倾斜，坐直。"
            case .standard: "坐姿标准。"
            }
        }
    }

    static func recovery(for postureClass: PostureClass, style: ReminderStyle = .gentle) -> String {
        switch style {
        case .gentle: "坐姿已恢复，保持这个舒服的状态。"
        case .strict: "已恢复标准坐姿，继续保持。"
        case .humorous: "赞，坐姿回归正轨，继续保持！"
        case .concise: "坐姿已恢复。"
        }
    }
}

/// 语音提醒节流：按“提醒间隔”限制重复语音提醒，并保证恢复提示仅针对实际播报过提醒的异常片段。
struct VoiceReminderGate: Equatable, Sendable {
    private(set) var lastReminderDate: Date?
    private(set) var activeEpisodeAnnounced = false

    mutating func reset() {
        lastReminderDate = nil
        activeEpisodeAnnounced = false
    }

    /// 确认异常事件是否应播报语音提醒；间隔内或语音关闭时抑制播报。
    mutating func consumeConfirmedAbnormal(now: Date, intervalMinutes: Int, voiceEnabled: Bool) -> Bool {
        guard voiceEnabled else {
            activeEpisodeAnnounced = false
            return false
        }
        let interval = TimeInterval(max(1, intervalMinutes) * 60)
        if let lastReminderDate, now.timeIntervalSince(lastReminderDate) < interval {
            activeEpisodeAnnounced = false
            return false
        }
        lastReminderDate = now
        activeEpisodeAnnounced = true
        return true
    }

    /// 恢复事件是否应播报正向反馈；仅在本次异常片段确实播报过提醒且语音开启时播报。
    mutating func consumeRecovered(voiceEnabled: Bool) -> Bool {
        let announced = activeEpisodeAnnounced
        activeEpisodeAnnounced = false
        return voiceEnabled && announced
    }

    /// 异常片段因无人、指标丢失、类别切换或开始校准而收尾时，清除待播报恢复标记但不播报。
    mutating func discardPendingRecovery() {
        activeEpisodeAnnounced = false
    }
}

@MainActor
protocol SpeechReminderPlaying: AnyObject {
    func speak(_ text: String)
    func stop()
}

/// 系统 TTS 语音提醒（AVSpeechSynthesizer，本机离线）。
@MainActor
final class SpeechReminderPlayer: SpeechReminderPlaying {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String) {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
