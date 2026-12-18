import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("坐姿提醒") {
                    Stepper(value: $settings.reminderIntervalMinutes, in: 5...120, step: 5) {
                        LabeledContent("提醒间隔", value: "\(settings.reminderIntervalMinutes) 分钟")
                    }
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
            }
            .navigationTitle("设置")
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
