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
                VStack(alignment: .leading, spacing: 14) {
                    scopeCard(origin: $model.origin, period: $model.period)
                    postureCard
                    environmentCard
                    aiCard(modelSource: $settings.analysisModelSource)
                    // 为 iOS 27 悬浮 TabBar 预留底部滚动空间，避免最后一块内容被遮挡。
                    Color.clear
                        .frame(height: 72)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 4)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("智能分析")
        }
        .task { reloadFromQuery() }
        .onChange(of: sessions.count) { _, _ in reloadFromQuery() }
        .onChange(of: measurements.count) { _, _ in reloadFromQuery() }
        .onChange(of: settings.analysisModelSource) { _, _ in model.modelSourceDidChange() }
        .onChange(of: settings.cloudBaseURL) { _, _ in model.modelSourceDidChange() }
        .onChange(of: settings.cloudModel) { _, _ in model.modelSourceDidChange() }
        .onChange(of: settings.cloudAPIKey) { _, _ in model.modelSourceDidChange() }
    }

    private func reloadFromQuery() {
        model.reload(
            postureInputs: sessions.compactMap(\.statInput),
            measurementInputs: measurements.compactMap(\.statInput)
        )
    }

    // MARK: - 统计范围

    private func scopeCard(origin: Binding<RecordOrigin>, period: Binding<AnalysisPeriod>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("统计范围")
                    .font(.headline)
                Spacer(minLength: 8)
                Text(model.origin.badgeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(originAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(originAccent.opacity(0.12), in: Capsule())
                    .accessibilityIdentifier("analysis-origin-badge")
            }
            HStack(spacing: 8) {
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
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - 姿态统计

    private var postureCard: some View {
        let stats = model.postureStats
        return VStack(alignment: .leading, spacing: 10) {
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
                    Text("有效时长不含无人/检测中（本期 \(InsightsFormatting.duration(stats.noPersonSeconds))）。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                emptyState(text: model.origin.emptyHint, identifier: "analysis-empty-posture")
            }
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func statGrid(_ stats: PosturePeriodStats) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            statTile(title: "有效监测时长", value: InsightsFormatting.duration(stats.effectiveSeconds), identifier: "stat-effective")
            statTile(title: "参考姿态占比", value: InsightsFormatting.percent(stats.standardRatio), identifier: "stat-ratio")
            statTile(title: "异常时长", value: InsightsFormatting.duration(stats.abnormalSeconds), identifier: "stat-abnormal")
            statTile(title: "确认异常次数", value: "\(stats.reminderCount) 次", identifier: "stat-reminders")
        }
    }

    private func statTile(title: String, value: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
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
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func trendSection(_ stats: PosturePeriodStats) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("变化趋势（\(stats.period.comparisonLabel)）")
                .font(.subheadline.weight(.semibold))
            if stats.hasComparison {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 6) {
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
                        title: "确认异常次数",
                        deltaText: InsightsFormatting.signedCount(stats.reminderCountDelta),
                        delta: Double(stats.reminderCountDelta),
                        higherIsBetter: false
                    )
                }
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
        return HStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 2)
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(color)
            Text(deltaText)
                .font(.caption2.weight(.medium))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private func chartSection(_ stats: PosturePeriodStats) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("每日姿态时长")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("单位：分钟")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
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
            .chartXAxis {
                if stats.period == .today, let day = stats.dailyPoints.first?.day {
                    AxisMarks(values: [day]) { _ in
                        AxisTick()
                        AxisValueLabel {
                            Text(InsightsFormatting.dayLabel(day))
                        }
                    }
                } else {
                    AxisMarks(values: stats.dailyPoints.map(\.day)) { value in
                        AxisTick()
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(InsightsFormatting.dayLabel(date))
                            }
                        }
                    }
                }
            }
            .chartLegend(position: .bottom, spacing: 4)
            .frame(height: 156)
            .accessibilityIdentifier("analysis-chart")
        }
    }

    // MARK: - 环境摘要

    private var environmentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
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
                    : "暂无模拟环境测量记录。可在“测量”的照片模拟空间保存记录。"
                emptyState(text: hint, identifier: "analysis-empty-env")
            } else {
                ForEach(model.environmentSummary.items) { item in
                    environmentRow(item)
                }
                Text("趋势仅比较数值，不比较不同 AR 会话的世界坐标。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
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
                        if let delta = item.valueDeltaMeters {
                            Text(InsightsFormatting.signedCentimeters(delta))
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.blue)
                            Text("较上次")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(item.history.count >= 2 ? "无可比数据" : "首次记录")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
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
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("analysis-env-\(item.item.rawValue)")
    }

    // MARK: - AI 综合分析

    private func aiCard(modelSource: Binding<AnalysisModelSource>) -> some View {
        let blocker = model.generateBlocker(settings: settings)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("AI 综合分析")
                    .font(.headline)
                Spacer(minLength: 8)
                modelSourceMenu(modelSource: modelSource)
            }

            Button {
                Task { await model.generate(settings: settings) }
            } label: {
                Label(model.report == nil ? "生成分析报告" : "重新生成分析报告", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
            }
            .buttonStyle(GenerateButtonStyle(isBlocked: blocker != nil))
            .disabled(blocker != nil)
            .accessibilityIdentifier("analysis-generate")

            if model.isGenerating {
                ProgressView("正在生成分析报告…")
                    .frame(maxWidth: .infinity)
            } else if let blocker {
                Label(blocker, systemImage: "info.circle.fill")
                    .font(.caption)
                    .foregroundStyle(blocker.contains("暂无") ? Color.secondary : Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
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
            Text("仅发送结构化统计与测量数值，不上传摄像头画面；真实与模拟记录分开分析。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func modelSourceMenu(modelSource: Binding<AnalysisModelSource>) -> some View {
        let current = modelSource.wrappedValue
        return Menu {
            ForEach(AnalysisModelSource.allCases) { source in
                Button {
                    modelSource.wrappedValue = source
                } label: {
                    if current == source {
                        Label(source.title, systemImage: "checkmark")
                    } else {
                        Text(source.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: current == .local ? "cpu" : "cloud")
                    .font(.caption2)
                Text(current.title)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.tertiarySystemFill), in: Capsule())
        }
        .accessibilityIdentifier("analysis-model-source")
        .accessibilityLabel("模型来源：\(current.title)")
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
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier(identifier)
    }
}

private struct GenerateButtonStyle: ButtonStyle {
    let isBlocked: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isBlocked ? Color.secondary : Color.white)
            .background(
                isBlocked ? Color(.tertiarySystemFill) : Color.accentColor,
                in: Capsule()
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
