import Foundation
import FoundationModels

protocol AnalysisReportProviding: Sendable {
    var providerName: String { get }
    func generateReport(context: AnalysisReportContext) async throws -> AnalysisReportContent
}

enum AnalysisProviderError: LocalizedError, Equatable {
    case modelUnavailable(String)
    case invalidConfiguration(String)
    case invalidResponse(String)
    case network(String)
    case server(statusCode: Int, message: String)
    case emptyReport

    var errorDescription: String? {
        switch self {
        case .modelUnavailable(let reason):
            return "本地模型不可用：\(reason)"
        case .invalidConfiguration(let message):
            return "云端模型配置无效：\(message)"
        case .invalidResponse(let message):
            return "模型响应解析失败：\(message)"
        case .network(let message):
            return message
        case .server(let statusCode, let message):
            let detail = message.isEmpty ? "无错误详情" : message
            return "云端模型请求失败（HTTP \(statusCode)）：\(detail)"
        case .emptyReport:
            return "模型返回的分析内容为空或不完整"
        }
    }
}

enum LocalModelAvailability: Equatable, Sendable {
    case available
    case unavailable(String)

    static func current() -> LocalModelAvailability {
        #if targetEnvironment(simulator)
        return .unavailable("模拟器不支持端侧 Foundation Models")
        #else
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case .unavailable(let reason):
            return .unavailable(describe(reason))
        @unknown default:
            return .unavailable("端侧模型当前不可用")
        }
        #endif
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

/// 本地 Foundation Models 结构化输出结构。
@Generable
struct GeneratedAnalysisReport {
    @Guide(description: "总体总结，2-3 句简体中文")
    var summary: String

    @Guide(description: "习惯分析，结合趋势指出主要问题")
    var habitAnalysis: String

    @Guide(description: "3-5 条具体可执行的中文调整建议")
    var suggestions: [String]
}

struct LocalFoundationModelProvider: AnalysisReportProviding {
    var providerName: String { "Apple Foundation Models（本地）" }

    func generateReport(context: AnalysisReportContext) async throws -> AnalysisReportContent {
        switch LocalModelAvailability.current() {
        case .available:
            break
        case .unavailable(let reason):
            throw AnalysisProviderError.modelUnavailable(reason)
        }

        let session = LanguageModelSession(instructions: AnalysisReportPrompt.systemInstructions)
        let response: LanguageModelSession.Response<GeneratedAnalysisReport>
        do {
            response = try await session.respond(
                to: AnalysisReportPrompt.userPrompt(for: context),
                generating: GeneratedAnalysisReport.self
            )
        } catch {
            throw AnalysisProviderError.invalidResponse("端侧模型生成失败：\(error.localizedDescription)")
        }
        let generated = response.content
        let content = AnalysisReportContent(
            summary: generated.summary.trimmingCharacters(in: .whitespacesAndNewlines),
            habitAnalysis: generated.habitAnalysis.trimmingCharacters(in: .whitespacesAndNewlines),
            suggestions: generated.suggestions
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
        guard content.isValid else { throw AnalysisProviderError.emptyReport }
        return content
    }
}

/// OpenAI 兼容云端模型（如 DeepSeek 等服务）。只发送结构化统计与测量数值，不含摄像头画面。
struct OpenAICompatibleProvider: AnalysisReportProviding {
    let config: CloudModelConfig
    private let session: URLSession

    init(config: CloudModelConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    var providerName: String {
        let model = config.trimmedModel
        return model.isEmpty ? "云端模型（OpenAI 兼容）" : "云端模型（\(model)）"
    }

    func generateReport(context: AnalysisReportContext) async throws -> AnalysisReportContent {
        if let message = config.validationMessage {
            throw AnalysisProviderError.invalidConfiguration(message)
        }
        guard let url = config.endpointURL else {
            throw AnalysisProviderError.invalidConfiguration("Base URL 格式无效")
        }

        let payload = OpenAIChatRequest(
            model: config.trimmedModel,
            messages: [
                .init(role: "system", content: AnalysisReportPrompt.systemInstructions),
                .init(role: "user", content: AnalysisReportPrompt.cloudUserPrompt(for: context))
            ],
            temperature: 0.3,
            responseFormat: .init(type: "json_object")
        )
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.trimmedAPIKey)", forHTTPHeaderField: "Authorization")
        do {
            request.httpBody = try JSONEncoder().encode(payload)
        } catch {
            throw AnalysisProviderError.invalidResponse("无法编码请求：\(error.localizedDescription)")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AnalysisProviderError.network("云端请求失败：\(error.localizedDescription)")
        }
        guard let http = response as? HTTPURLResponse else {
            throw AnalysisProviderError.invalidResponse("云端响应不是有效的 HTTP 响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = Self.parseErrorMessage(from: data)
                ?? String(String(decoding: data, as: UTF8.self).prefix(200))
            throw AnalysisProviderError.server(statusCode: http.statusCode, message: message)
        }

        let decoded: OpenAIChatResponse
        do {
            decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        } catch {
            throw AnalysisProviderError.invalidResponse("无法解析云端响应：\(error.localizedDescription)")
        }
        guard let content = decoded.choices.first?.message.content,
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AnalysisProviderError.emptyReport
        }
        return try Self.parseReportContent(content)
    }

    /// 解析模型返回的报告 JSON，兼容被 Markdown 代码块包裹或带少量说明文字的输出。
    static func parseReportContent(_ raw: String) throws -> AnalysisReportContent {
        let cleaned = stripCodeFence(raw)
        let jsonText: String
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start < end {
            jsonText = String(cleaned[start...end])
        } else {
            jsonText = cleaned
        }
        let content: AnalysisReportContent
        do {
            content = try JSONDecoder().decode(AnalysisReportContent.self, from: Data(jsonText.utf8))
        } catch {
            throw AnalysisProviderError.invalidResponse("模型返回内容不是报告 JSON：\(error.localizedDescription)")
        }
        let normalized = AnalysisReportContent(
            summary: content.summary.trimmingCharacters(in: .whitespacesAndNewlines),
            habitAnalysis: content.habitAnalysis.trimmingCharacters(in: .whitespacesAndNewlines),
            suggestions: content.suggestions
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
        guard normalized.isValid else { throw AnalysisProviderError.emptyReport }
        return normalized
    }

    private static func stripCodeFence(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            if let firstNewline = text.firstIndex(of: "\n") {
                text = String(text[text.index(after: firstNewline)...])
            }
            if let fenceRange = text.range(of: "```", options: .backwards) {
                text = String(text[..<fenceRange.lowerBound])
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseErrorMessage(from data: Data) -> String? {
        struct ErrorEnvelope: Decodable {
            struct Body: Decodable { let message: String? }
            let error: Body?
        }
        guard let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data),
              let message = envelope.error?.message,
              !message.isEmpty else {
            return nil
        }
        return message
    }
}

private struct OpenAIChatRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    struct ResponseFormat: Encodable {
        let type: String
    }

    let model: String
    let messages: [Message]
    let temperature: Double
    let responseFormat: ResponseFormat

    enum CodingKeys: String, CodingKey {
        case model
        case messages
        case temperature
        case responseFormat = "response_format"
    }
}

private struct OpenAIChatResponse: Decodable {
    struct Choice: Decodable {
        let message: Message
    }

    struct Message: Decodable {
        let content: String?
    }

    let choices: [Choice]
}
