import Charts
import SwiftData
import SwiftUI

struct AIAnalysisScreen: View {
    @Environment(AppSettings.self) private var settings
    @Query(sort: \MonitoringSessionRecord.startedAt, order: .reverse)
    private var sessions: [MonitoringSessionRecord]
    @Query(sort: \MeasurementRecord.createdAt, order: .reverse)
    private var measurements: [MeasurementRecord]
    @State private var model = AIAnalysisViewModel()

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    scopeCard(origin: $model.origin, period: $model.period)
                    postureCard
                    environmentCard
                    aiCard(modelSource: $settings.analysisModelSource)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("智能分析")
        }
        .task { reloadFromQuery() }
        .onChange(of: sessions.count) { _, _ in reloadFromQuery() }
        .onChange(of: measurements.count) { _, _ in reloadFromQuery() }
    }

    private func reloadFromQuery() {
        model.reload(
            postureInputs: sessions.compactMap(\.statInput),
            measurementInputs: measurements.compactMap(\.statInput)
        )
    }

    // MARK: - 统计范围

    private func scopeCard(origin: Binding<RecordOrigin>, period: Binding<AnalysisPeriod>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("统计范围")
                    .font(.headline)
                Spacer()
                Text(model.origin.badgeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(originAccent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(originAccent.opacity(0.12), in: Capsule())
                    .accessibilityIdentifier("analysis-origin-badge")
            }
            Picker("记录来源", selection: origin) {
                ForEach(RecordOrigin.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("analysis-origin-picker")

            Picker("时间范围", selection: period) {
                ForEach(AnalysisPeriod.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("analysis-period-picker")
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - 姿态统计

    private var postureCard: some View {
        let stats = model.postureStats
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("姿态统计")
                    .font(.headline)
                Spacer()
                Text("\(model.origin.title) · \(model.period.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if stats.hasData {
                statGrid(stats)
                trendSection(stats)
                chartSection(stats)
                if stats.noPersonSeconds > 0 {
                    Text("有效监测时长只统计标准 / 疑似 / 确认姿态，不含无人时段（本期无人或检测中 \(InsightsFormatting.duration(stats.noPersonSeconds))）。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                emptyState(text: model.origin.emptyHint, identifier: "analysis-empty-posture")
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func statGrid(_ stats: PosturePeriodStats) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            statTile(title: "有效监测时长", value: InsightsFormatting.duration(stats.effectiveSeconds), identifier: "stat-effective")
            statTile(title: "参考姿态占比", value: InsightsFormatting.percent(stats.standardRatio), identifier: "stat-ratio")
            statTile(title: "异常时长", value: InsightsFormatting.duration(stats.abnormalSeconds), identifier: "stat-abnormal")
            statTile(title: "提醒次数", value: "\(stats.reminderCount) 次", identifier: "stat-reminders")
        }
    }

    private func statTile(title: String, value: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func trendSection(_ stats: PosturePeriodStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("变化趋势（\(stats.period.comparisonLabel)）")
                .font(.subheadline.weight(.semibold))
            if stats.hasComparison {
                trendRow(
                    title: "参考姿态占比",
                    deltaText: InsightsFormatting.signedPercentPoints(stats.standardRatioDeltaPoints),
                    delta: stats.standardRatioDeltaPoints,
                    higherIsBetter: true
                )
                trendRow(
                    title: "异常时长",
                    deltaText: InsightsFormatting.signedDuration(stats.abnormalSecondsDelta),
                    delta: stats.abnormalSecondsDelta,
                    higherIsBetter: false
                )
                trendRow(
                    title: "有效监测时长",
                    deltaText: InsightsFormatting.signedDuration(stats.effectiveSecondsDelta),
                    delta: stats.effectiveSecondsDelta,
                    higherIsBetter: true,
                    neutral: true
                )
                trendRow(
                    title: "提醒次数",
                    deltaText: InsightsFormatting.signedCount(stats.reminderCountDelta),
                    delta: Double(stats.reminderCountDelta),
                    higherIsBetter: false
                )
            } else {
                Text("上一周期暂无记录，暂无法比较变化趋势。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func trendRow(
        title: String,
        deltaText: String,
        delta: Double?,
        higherIsBetter: Bool,
        neutral: Bool = false
    ) -> some View {
        let color: Color = {
            guard let delta, delta != 0 else { return .secondary }
            if neutral { return .blue }
            return (delta > 0) == higherIsBetter ? .green : .orange
        }()
        let icon: String = {
            guard let delta, delta != 0 else { return "minus" }
            return delta > 0 ? "arrow.up.right" : "arrow.down.right"
        }()
        return HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(color)
            Text(deltaText)
                .font(.caption.weight(.medium))
                .foregroundStyle(color)
        }
    }

    private func chartSection(_ stats: PosturePeriodStats) -> some View {
        Chart {
            ForEach(stats.dailyPoints) { point in
                BarMark(
                    x: .value("日期", point.day, unit: .day),
                    y: .value("分钟", point.standardMinutes)
                )
                .foregroundStyle(by: .value("类型", "参考姿态"))
                .cornerRadius(3)
                BarMark(
                    x: .value("日期", point.day, unit: .day),
                    y: .value("分钟", point.abnormalMinutes)
                )
                .foregroundStyle(by: .value("类型", "异常姿态"))
                .cornerRadius(3)
            }
        }
        .chartForegroundStyleScale(["参考姿态": Color.green, "异常姿态": Color.orange])
        .chartYAxisLabel("分钟")
        .chartXAxis {
            if stats.period == .today, let day = stats.dailyPoints.first?.day {
                AxisMarks(values: [day]) { _ in
                    AxisTick()
                    AxisValueLabel(format: .dateTime.month().day())
                }
            }
        }
        .chartLegend(position: .bottom)
        .frame(height: 180)
        .accessibilityIdentifier("analysis-chart")
    }

    // MARK: - 环境摘要

    private var environmentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("环境摘要")
                    .font(.headline)
                Spacer()
                Text("\(model.origin.title) · 共 \(model.environmentSummary.totalRecordCount) 条")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if model.environmentSummary.isEmpty {
                let hint = model.origin == .real
                    ? "暂无真实环境测量记录。请使用 AR 测量并保存记录。"
                    : "暂无模拟环境测量记录。可在“测量”的模拟空间保存记录。"
                emptyState(text: hint, identifier: "analysis-empty-env")
            } else {
                ForEach(model.environmentSummary.items) { item in
                    environmentRow(item)
                }
                Text("测量趋势只比较数值，不比较不同 AR 会话的世界坐标。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func environmentRow(_ item: MeasurementItemSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: item.item.icon)
                    .foregroundStyle(.blue)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.item.title)
                        .font(.subheadline.weight(.medium))
                    if let value = item.latestValueMeters {
                        Text("最新 \(InsightsFormatting.centimeters(value))")
                            .font(.title3.weight(.semibold))
                        Text("记录于 \(item.latest.createdAt.formatted(.dateTime.month().day().hour().minute())) · 共 \(item.history.count) 次有效记录")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("已记录地面基准点")
                            .font(.subheadline.weight(.semibold))
                        Text("记录于 \(item.latest.createdAt.formatted(.dateTime.month().day().hour().minute()))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if item.latestValueMeters != nil {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(InsightsFormatting.signedCentimeters(item.valueDeltaMeters))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(item.valueDeltaMeters == nil ? Color.secondary : Color.blue)
                        Text("较上次")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if item.history.count >= 2 {
                Chart(item.history) { point in
                    LineMark(
                        x: .value("时间", point.date),
                        y: .value("厘米", point.valueMeters * 100)
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(.blue)
                    PointMark(
                        x: .value("时间", point.date),
                        y: .value("厘米", point.valueMeters * 100)
                    )
                    .symbolSize(18)
                    .foregroundStyle(.blue)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 36)
                .accessibilityIdentifier("analysis-env-chart-\(item.item.rawValue)")
            }
        }
        .padding(12)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("analysis-env-\(item.item.rawValue)")
    }

    // MARK: - AI 综合分析

    private func aiCard(modelSource: Binding<AnalysisModelSource>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AI 综合分析")
                .font(.headline)
            Picker("模型来源", selection: modelSource) {
                ForEach(AnalysisModelSource.allCases) { source in
                    Text(source.title).tag(source)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("analysis-model-source")
            Text(modelSource.wrappedValue.detail)
                .font(.caption)
                .foregroundStyle(.secondary)

            if case .unavailable(let reason) = model.localAvailability,
               modelSource.wrappedValue == .local {
                Label("本地模型不可用：\(reason)", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if model.origin == .simulated {
                Label("当前基于模拟演示数据，生成的报告仅用于演示，不代表真实使用情况。", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Button {
                Task { await model.generate(settings: settings) }
            } label: {
                Label(model.report == nil ? "生成分析报告" : "重新生成分析报告", systemImage: "sparkles")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.generateBlocker(settings: settings) != nil)
            .accessibilityIdentifier("analysis-generate")

            if model.isGenerating {
                ProgressView("正在生成分析报告…")
                    .frame(maxWidth: .infinity)
            } else if let blocker = model.generateBlocker(settings: settings) {
                Text(blocker)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("analysis-generate-hint")
            }
            if let error = model.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("analysis-error")
            }
            if let report = model.report {
                reportCard(report)
            }
            Text("仅将本机确定性计算得到的统计与测量数值组织为结构化上下文交给所选模型，不上传摄像头画面；真实与模拟记录分开分析。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func reportCard(_ report: AnalysisReportContent) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("分析报告")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                if let provider = model.reportProviderName {
                    Text(provider)
                }
                if let origin = model.reportOrigin {
                    Text("· \(origin.title)")
                }
                if let period = model.reportPeriod {
                    Text("· \(period.title)")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            if model.reportOrigin == .simulated {
                Text("基于模拟演示数据，非真实使用报告")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
            }
            reportSection(title: "总体总结", icon: "doc.text", text: report.summary)
            reportSection(title: "习惯分析", icon: "chart.line.uptrend.xyaxis", text: report.habitAnalysis)
            VStack(alignment: .leading, spacing: 6) {
                Label("调整建议", systemImage: "checklist")
                    .font(.subheadline.weight(.semibold))
                ForEach(Array(report.suggestions.enumerated()), id: \.offset) { index, suggestion in
                    HStack(alignment: .top, spacing: 6) {
                        Text("\(index + 1).")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(suggestion)
                            .font(.footnote)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("analysis-report")
    }

    private func reportSection(title: String, icon: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
            Text(text)
                .font(.footnote)
                .textSelection(.enabled)
        }
    }

    private var originAccent: Color {
        model.origin == .real ? .green : .orange
    }

    private func emptyState(text: String, identifier: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier(identifier)
    }
}
