import SwiftUI

struct AIAnalysisScreen: View {
    @Environment(AppSettings.self) private var settings
    @State private var model = PostureAIModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    availabilityCard
                    contextCard
                    generateButton
                    if model.isGenerating {
                        ProgressView("端侧模型生成中…")
                    }
                    if let error = model.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                    if !model.response.isEmpty {
                        responseCard
                    }
                    Text("本地优先：仅将本机汇总后的文本数据交给系统端侧模型，不上传摄像头画面。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("智能分析")
        }
        .onAppear { model.refreshAvailability() }
    }

    private var availabilityCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: availabilityIcon)
                .foregroundStyle(availabilityColor)
            VStack(alignment: .leading, spacing: 4) {
                Text("Foundation Models 端侧模型")
                    .font(.headline)
                Text(availabilityText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var contextCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("本机汇总数据")
                .font(.headline)
            LabeledContent("最近姿态", value: settings.latestSnapshot?.state.displayName ?? "暂无")
            if let angle = settings.latestSnapshot?.trunkAngleDegrees {
                LabeledContent("躯干倾斜角", value: String(format: "%.0f°", angle))
            }
            LabeledContent(
                "最近测距",
                value: settings.latestMeasurementMeters.map { String(format: "%.1f 厘米", $0 * 100) } ?? "暂无"
            )
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var generateButton: some View {
        Button {
            Task {
                await model.generate(
                    snapshot: settings.latestSnapshot,
                    measurementMeters: settings.latestMeasurementMeters
                )
            }
        } label: {
            Label("生成姿态建议", systemImage: "sparkles")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!isAvailable || model.isGenerating)
    }

    private var responseCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("端侧模型建议")
                .font(.headline)
            Text(model.response)
                .font(.body)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var isAvailable: Bool {
        model.availability == .available
    }

    private var availabilityText: String {
        switch model.availability {
        case .available:
            return "可用，可调用系统端侧模型"
        case .unavailable(let reason):
            return reason
        }
    }

    private var availabilityColor: Color {
        isAvailable ? .green : .orange
    }

    private var availabilityIcon: String {
        isAvailable ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
    }
}
