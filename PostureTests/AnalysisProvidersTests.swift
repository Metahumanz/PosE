import Foundation
import Testing
@testable import Posture

@Suite("AnalysisProviders", .serialized)
struct AnalysisProvidersTests {
    @Test("云端配置校验与端点拼接")
    func cloudConfigValidation() {
        let valid = CloudModelConfig(baseURL: "https://api.deepseek.com/v1/", model: "deepseek-chat", apiKey: "sk-test")
        #expect(valid.endpointURL?.absoluteString == "https://api.deepseek.com/v1/chat/completions")
        #expect(valid.isValid)

        let withSuffix = CloudModelConfig(baseURL: "https://api.deepseek.com/v1/chat/completions", model: "m", apiKey: "k")
        #expect(withSuffix.endpointURL?.absoluteString == "https://api.deepseek.com/v1/chat/completions")

        let invalidScheme = CloudModelConfig(baseURL: "ftp://example.com/v1", model: "m", apiKey: "k")
        #expect(invalidScheme.endpointURL == nil)
        #expect(invalidScheme.validationMessage?.contains("Base URL") == true)

        let empty = CloudModelConfig(baseURL: "", model: "", apiKey: "")
        #expect(empty.validationMessage == "请填写云端模型 Base URL")
        #expect(CloudModelConfig(baseURL: "https://a.test", model: "", apiKey: "k").validationMessage?.contains("模型名称") == true)
        #expect(CloudModelConfig(baseURL: "https://a.test", model: "m", apiKey: "").validationMessage?.contains("API Key") == true)
    }

    @Test("OpenAI 兼容接口发送结构化上下文并解析 JSON 报告")
    func cloudSuccess() async throws {
        defer { MockURLProtocol.handler = nil }
        let calendar = Self.makeCalendar()
        let now = Self.utcDate(2026, 12, 19, calendar: calendar)
        let stats = PostureStatistics.compute(
            inputs: [
                SessionStatInput(
                    startedAt: now,
                    origin: .real,
                    standardSeconds: 120,
                    suspectSeconds: 0,
                    confirmedSeconds: 60,
                    noPersonSeconds: 30,
                    reminderCount: 1
                )
            ],
            origin: .real,
            period: .today,
            now: now,
            calendar: calendar
        )
        let environment = EnvironmentSummarizer.summarize(
            inputs: [.init(item: .deskHeight, valueMeters: 0.74, createdAt: now, origin: .real)],
            origin: .real
        )
        let context = AnalysisReportContextBuilder.build(posture: stats, environment: environment, now: now, calendar: calendar)

        final class Captured: @unchecked Sendable {
            var request: URLRequest?
            var body: Data?
        }
        let captured = Captured()
        MockURLProtocol.handler = { request in
            captured.request = request
            captured.body = MockURLProtocol.bodyData(from: request)
            let content = "```json\n{\"summary\":\"总体总结\",\"habitAnalysis\":\"习惯分析\",\"suggestions\":[\"建议一\",\"建议二\",\"建议三\"]}\n```"
            let payload: [String: Any] = ["choices": [["message": ["content": content]]]]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let response = HTTPURLResponse(
                url: request.url ?? URL(string: "https://example.test")!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, data)
        }

        let provider = OpenAICompatibleProvider(
            config: CloudModelConfig(baseURL: "https://example.test/v1/", model: "deepseek-chat", apiKey: "sk-test"),
            session: makeMockSession()
        )
        let report = try await provider.generateReport(context: context)
        #expect(report == AnalysisReportContent(summary: "总体总结", habitAnalysis: "习惯分析", suggestions: ["建议一", "建议二", "建议三"]))

        let request = try #require(captured.request)
        #expect(request.url?.absoluteString == "https://example.test/v1/chat/completions")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")

        let body = try #require(captured.body)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == "deepseek-chat")
        #expect((json["response_format"] as? [String: Any])?["type"] as? String == "json_object")
        let messages = try #require(json["messages"] as? [[String: Any]])
        #expect(messages.count == 2)
        #expect(messages[0]["role"] as? String == "system")
        let userContent = try #require(messages[1]["content"] as? String)
        #expect(userContent.contains("\"origin\""))
        #expect(userContent.contains("\"effectiveMinutes\""))
        #expect(userContent.contains("\"standardRatioPercent\""))
        #expect(userContent.contains("桌面高度"))
        #expect(!userContent.contains("startX"))
        #expect(!userContent.contains("endX"))
    }

    @Test("云端返回错误状态码时抛出可读错误")
    func cloudServerError() async {
        defer { MockURLProtocol.handler = nil }
        MockURLProtocol.handler = { request in
            let data = Data("{\"error\":{\"message\":\"无效的 API Key\"}}".utf8)
            let response = HTTPURLResponse(
                url: request.url ?? URL(string: "https://example.test")!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, data)
        }
        let provider = OpenAICompatibleProvider(
            config: CloudModelConfig(baseURL: "https://example.test/v1", model: "m", apiKey: "bad"),
            session: makeMockSession()
        )
        do {
            _ = try await provider.generateReport(context: Self.emptyContext())
            Issue.record("预期抛出服务端错误")
        } catch let error as AnalysisProviderError {
            #expect(error == .server(statusCode: 401, message: "无效的 API Key"))
            #expect(error.localizedDescription.contains("HTTP 401"))
            #expect(error.localizedDescription.contains("无效的 API Key"))
        } catch {
            Issue.record("错误类型不符：\(error)")
        }
    }

    @Test("云端返回非报告 JSON 时抛出解析错误")
    func cloudInvalidContent() async {
        defer { MockURLProtocol.handler = nil }
        MockURLProtocol.handler = { request in
            let payload: [String: Any] = ["choices": [["message": ["content": "不是 JSON 报告"]]]]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let response = HTTPURLResponse(
                url: request.url ?? URL(string: "https://example.test")!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, data)
        }
        let provider = OpenAICompatibleProvider(
            config: CloudModelConfig(baseURL: "https://example.test/v1", model: "m", apiKey: "k"),
            session: makeMockSession()
        )
        do {
            _ = try await provider.generateReport(context: Self.emptyContext())
            Issue.record("预期抛出解析错误")
        } catch let error as AnalysisProviderError {
            guard case .invalidResponse = error else {
                Issue.record("预期 invalidResponse，实际 \(error)")
                return
            }
        } catch {
            Issue.record("错误类型不符：\(error)")
        }
    }

    @Test("配置缺失时不发起网络请求")
    func missingConfigurationDoesNotSend() async {
        defer { MockURLProtocol.handler = nil }
        final class Counter: @unchecked Sendable {
            var count = 0
        }
        let counter = Counter()
        MockURLProtocol.handler = { _ in
            counter.count += 1
            throw URLError(.badURL)
        }
        let provider = OpenAICompatibleProvider(
            config: CloudModelConfig(baseURL: "https://example.test/v1", model: "m", apiKey: ""),
            session: makeMockSession()
        )
        do {
            _ = try await provider.generateReport(context: Self.emptyContext())
            Issue.record("预期抛出配置错误")
        } catch let error as AnalysisProviderError {
            guard case .invalidConfiguration = error else {
                Issue.record("预期 invalidConfiguration，实际 \(error)")
                return
            }
            #expect(counter.count == 0)
        } catch {
            Issue.record("错误类型不符：\(error)")
        }
    }

    @Test("网络不可达时抛出网络错误")
    func networkFailure() async {
        defer { MockURLProtocol.handler = nil }
        MockURLProtocol.handler = { _ in
            throw URLError(.notConnectedToInternet)
        }
        let provider = OpenAICompatibleProvider(
            config: CloudModelConfig(baseURL: "https://example.test/v1", model: "m", apiKey: "k"),
            session: makeMockSession()
        )
        do {
            _ = try await provider.generateReport(context: Self.emptyContext())
            Issue.record("预期抛出网络错误")
        } catch let error as AnalysisProviderError {
            guard case .network = error else {
                Issue.record("预期 network，实际 \(error)")
                return
            }
        } catch {
            Issue.record("错误类型不符：\(error)")
        }
    }

    @Test("解析带代码块与说明文字的报告 JSON")
    func parseReportContent() throws {
        let content = "这里是报告：\n```json\n{\"summary\":\" S \",\"habitAnalysis\":\"H\",\"suggestions\":[\" A \",\"\",\"B\",\"  \",\"C\"]}\n```\n完成"
        let report = try OpenAICompatibleProvider.parseReportContent(content)
        #expect(report == AnalysisReportContent(summary: "S", habitAnalysis: "H", suggestions: ["A", "B", "C"]))

        #expect(throws: AnalysisProviderError.emptyReport) {
            _ = try OpenAICompatibleProvider.parseReportContent("{\"summary\":\"\",\"habitAnalysis\":\"H\",\"suggestions\":[\"A\",\"B\",\"C\"]}")
        }
        #expect(throws: AnalysisProviderError.self) {
            _ = try OpenAICompatibleProvider.parseReportContent("完全不是 JSON")
        }
    }

    @Test("本地与云端共用结构校验：清理空建议后必须为 3–5 条")
    func sharedReportStructureValidation() throws {
        let tooFew = AnalysisReportContent(summary: " S ", habitAnalysis: "H", suggestions: ["A", " ", "B", ""])
        #expect(!tooFew.isValid)
        let valid = AnalysisReportContent(summary: " S ", habitAnalysis: " H ", suggestions: [" A ", "", "B", "C", "D"])
        #expect(valid.isValid)
        #expect(valid.normalized == AnalysisReportContent(summary: "S", habitAnalysis: "H", suggestions: ["A", "B", "C", "D"]))
        let tooMany = AnalysisReportContent(summary: "S", habitAnalysis: "H", suggestions: ["1", "2", "3", "4", "5", "6"])
        #expect(!tooMany.isValid)
        #expect(throws: AnalysisProviderError.emptyReport) {
            _ = try OpenAICompatibleProvider.parseReportContent(
                "{\"summary\":\"S\",\"habitAnalysis\":\"H\",\"suggestions\":[\"1\",\"2\"]}"
            )
        }
    }

    // MARK: - Helpers

    private func makeMockSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private static func makeCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        return calendar
    }

    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    private static func emptyContext() -> AnalysisReportContext {
        let calendar = makeCalendar()
        let now = utcDate(2026, 12, 19, calendar: calendar)
        let stats = PostureStatistics.compute(inputs: [], origin: .simulated, period: .today, now: now, calendar: calendar)
        return AnalysisReportContextBuilder.build(
            posture: stats,
            environment: EnvironmentSummarizer.summarize(inputs: [], origin: .simulated),
            now: now,
            calendar: calendar
        )
    }
}

@Suite("KeychainStore", .serialized)
struct KeychainStoreTests {
    @Test("API Key 可在钥匙串保存、读取、覆盖与删除")
    func roundTrip() {
        let account = "test.\(UUID().uuidString)"
        defer { KeychainStore.delete(account: account) }
        #expect(KeychainStore.read(account: account) == nil)
        #expect(KeychainStore.save("sk-first", account: account))
        #expect(KeychainStore.read(account: account) == "sk-first")
        #expect(KeychainStore.save("sk-second", account: account))
        #expect(KeychainStore.read(account: account) == "sk-second")
        KeychainStore.delete(account: account)
        #expect(KeychainStore.read(account: account) == nil)
    }

    @Test("保存空字符串等价于删除")
    func emptyValueDeletes() {
        let account = "test.\(UUID().uuidString)"
        defer { KeychainStore.delete(account: account) }
        #expect(KeychainStore.save("sk-value", account: account))
        #expect(KeychainStore.save("", account: account))
        #expect(KeychainStore.read(account: account) == nil)
    }
}

final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func bodyData(from request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}
