import Foundation
import FoundationModels
import Observation

@MainActor
@Observable
final class PostureAIModel {
    enum AvailabilityState: Equatable {
        case available
        case unavailable(String)
    }

    private(set) var availability: AvailabilityState = .unavailable("正在检查端侧模型…")
    private(set) var isGenerating = false
    private(set) var response = ""
    var errorMessage: String?

    func refreshAvailability() {
        switch SystemLanguageModel.default.availability {
        case .available:
            availability = .available
        case .unavailable(let reason):
            availability = .unavailable(Self.describe(reason))
        @unknown default:
            availability = .unavailable("端侧模型当前不可用")
        }
    }

    func generate(snapshot: PostureSnapshot?, measurementMeters: Double?) async {
        guard case .available = availability, !isGenerating else { return }
        isGenerating = true
        errorMessage = nil
        response = ""
        defer { isGenerating = false }

        let session = LanguageModelSession(
            instructions: "你是一名坐姿与人体工效学助理。请用简体中文给出简短、可执行、不过度医疗化的建议。"
        )
        do {
            let result = try await session.respond(to: Self.makePrompt(snapshot: snapshot, measurementMeters: measurementMeters))
            response = result.content
        } catch {
            errorMessage = "生成失败：\(error.localizedDescription)"
        }
    }

    private static func makePrompt(snapshot: PostureSnapshot?, measurementMeters: Double?) -> String {
        var lines = ["请根据以下本机汇总数据，给出 3 条简短的坐姿或工作环境改善建议。"]
        if let snapshot {
            var posture = "- 最近姿态：\(snapshot.state.displayName)，检测到 \(snapshot.jointCount) 个关键点"
            if let angle = snapshot.trunkAngleDegrees {
                posture += String(format: "，躯干倾斜角约 %.0f 度", angle)
            }
            lines.append(posture)
        } else {
            lines.append("- 最近姿态：暂无监测记录")
        }
        if let measurementMeters {
            lines.append(String(format: "- 最近环境测距：%.1f 厘米", measurementMeters * 100))
        } else {
            lines.append("- 最近环境测距：暂无测量记录")
        }
        return lines.joined(separator: "\n")
    }

    private static func describe(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return "当前设备不支持 Apple Intelligence 端侧模型"
        case .appleIntelligenceNotEnabled:
            return "Apple 智能尚未开启，请在系统设置中启用后重试"
        case .modelNotReady:
            return "端侧模型尚未就绪，请稍后再试"
        @unknown default:
            return "端侧模型当前不可用"
        }
    }
}
