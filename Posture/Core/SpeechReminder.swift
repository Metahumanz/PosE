import AVFoundation
import Foundation

enum PosturePhrases {
    static func reminder(for postureClass: PostureClass) -> String {
        switch postureClass {
        case .forwardHead: "检测到颈部前倾，请收下巴，让耳朵回到肩膀正上方。"
        case .trunkLean: "检测到躯干倾斜，请挺直背部，坐正身体。"
        case .standard: "坐姿标准，请继续保持。"
        }
    }

    static func recovery(for postureClass: PostureClass) -> String {
        "坐姿已恢复，请继续保持。"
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
