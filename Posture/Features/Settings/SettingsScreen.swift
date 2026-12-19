import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("坐姿提醒") {
                    Toggle("语音提醒", isOn: $settings.voiceReminderEnabled)
                    Stepper(value: $settings.reminderIntervalMinutes, in: 5...120, step: 5) {
                        LabeledContent("提醒间隔", value: "\(settings.reminderIntervalMinutes) 分钟")
                    }
                    Picker("语音文案风格", selection: $settings.reminderPhraseStyle) {
                        ForEach(ReminderStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings-reminder-style")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("文案示例（\(settings.reminderPhraseStyle.title)）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(PosturePhrases.reminder(for: .forwardHead, style: settings.reminderPhraseStyle))
                            .font(.footnote)
                    }
                }

                Section("AI 分析模型") {
                    Picker("模型来源", selection: $settings.analysisModelSource) {
                        ForEach(AnalysisModelSource.allCases) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings-model-source")
                    if settings.analysisModelSource == .cloud {
                        TextField("Base URL（如 https://api.deepseek.com/v1）", text: $settings.cloudBaseURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .accessibilityIdentifier("settings-cloud-base-url")
                        TextField("模型名称（如 deepseek-chat）", text: $settings.cloudModel)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("settings-cloud-model")
                        SecureField("API Key", text: $settings.cloudAPIKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("settings-cloud-api-key")
                        LabeledContent(
                            "API Key 状态",
                            value: settings.cloudAPIKey.isEmpty ? "未配置" : "已保存到钥匙串"
                        )
                        if let message = settings.cloudConfig.validationMessage, !settings.cloudBaseURL.isEmpty || !settings.cloudModel.isEmpty || !settings.cloudAPIKey.isEmpty {
                            Text(message)
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                        Text("Base URL 填 OpenAI 兼容地址，自动补全 /chat/completions；API Key 仅保存在本机钥匙串。云端仅接收结构化统计与测量数值，不上传摄像头画面。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("个人校准") {
                    LabeledContent("状态", value: calibrationStatusText)
                    if settings.calibration.isCalibrated {
                        LabeledContent(
                            "基准躯干角",
                            value: settings.calibration.baselineTrunkLeanDegrees.map { String(format: "%.1f°", $0) } ?? "未评估"
                        )
                        LabeledContent(
                            "基准头前倾比",
                            value: settings.calibration.baselineHeadForwardRatio.map { String(format: "%.2f", $0) } ?? "未评估"
                        )
                        LabeledContent("校准样本数", value: "\(settings.calibration.sampleCount)")
                    }
                    Button("清除校准", role: .destructive) {
                        settings.clearCalibration()
                    }
                    .disabled(!settings.calibration.isCalibrated)
                }

                Section("Siri 快捷指令") {
                    Label("“用 Posture 开始监测坐姿”", systemImage: "camera.viewfinder")
                    Label("“用 Posture 查询坐姿状态”", systemImage: "figure.seated.side")
                    Label("“用 Posture 设置坐姿提醒间隔”", systemImage: "bell.badge")
                    Text("也可以直接在 Siri 中对 Posture 说出上述指令。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("本机数据") {
                    LabeledContent("最近姿态", value: settings.latestSnapshot?.state.displayName ?? "暂无")
                    LabeledContent(
                        "最近测距",
                        value: settings.latestMeasurementMeters.map { String(format: "%.1f 厘米", $0 * 100) } ?? "暂无"
                    )
                }

                Section("关于") {
                    LabeledContent("版本", value: appVersion)
                    Text("摄像头画面仅在本机处理。PoseMon 仅作为开源设计参考（Apache 2.0），未复用其代码、模型与音频资产。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                // 为 iOS 27 悬浮 TabBar 预留底部滚动空间，保证最后一行可完整露出。
                Section {
                    Color.clear
                        .frame(height: 56)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .accessibilityHidden(true)
                }
            }
            .navigationTitle("设置")
        }
    }

    private var calibrationStatusText: String {
        guard settings.calibration.isCalibrated else { return "未校准（使用默认阈值）" }
        switch settings.calibration.calibrationScope {
        case .headOnly: return "已校准（仅头颈；躯干未评估）"
        case .trunkOnly: return "已校准（仅躯干；头颈未评估）"
        default: return "已校准"
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
