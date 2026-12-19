import AVFoundation
import SwiftData
import SwiftUI

struct PostureMonitorScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @State private var model = PoseMonitorViewModel()
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            ZStack {
                backdrop

                PoseOverlayView(
                    frame: model.currentFrame,
                    isMirrored: model.input == .camera && model.isFrontCamera
                )
                .ignoresSafeArea()

                if model.input == .camera && model.authorizationStatus != .authorized {
                    permissionView
                } else {
                    controlsOverlay
                }
            }
            .navigationTitle("姿态监测")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showHistory = true
                    } label: {
                        Label("记录", systemImage: "list.bullet.rectangle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(model.isRunning ? "结束" : "开始") {
                        Task {
                            if model.isRunning {
                                model.stop()
                            } else {
                                await model.start(modelContext: modelContext)
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showHistory) {
                MonitoringHistoryView()
            }
        }
        .task {
            if router.monitorCommand?.action == .stop {
                handleRouterCommandIfNeeded()
            } else {
                await model.autoStartIfNeeded(modelContext: modelContext)
                handleRouterCommandIfNeeded()
            }
        }
        .onChange(of: router.monitorCommand) { _, command in
            if command != nil {
                handleRouterCommandIfNeeded()
            }
        }
        .onDisappear { model.stop() }
    }

    /// 衔接 App Intents：复用监测页现有开始/结束业务流程。
    private func handleRouterCommandIfNeeded() {
        guard let command = router.monitorCommand else { return }
        router.consumeMonitorCommand(command.id)
        Task { @MainActor in
            switch command.action {
            case .start:
                await model.start(modelContext: modelContext)
            case .stop:
                model.stop()
            }
        }
    }

    @ViewBuilder
    private var backdrop: some View {
        if model.input == .camera,
           model.authorizationStatus == .authorized,
           let session = model.cameraSession {
            CameraPreviewView(session: session)
                .ignoresSafeArea()
        } else {
            LinearGradient(
                colors: [
                    Color(.systemTeal).opacity(0.35),
                    Color(.systemIndigo).opacity(0.35),
                    Color(.systemBackground)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var controlsOverlay: some View {
        VStack(spacing: 10) {
            statusCard
            if model.input == .camera {
                sideGuidanceCard
            }
            sourceCard
            if model.isCalibrating {
                calibrationCard
            }
            if let error = model.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }

            Spacer()

            Text(hintText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(stateColor)
                    .frame(width: 10, height: 10)
                Text(model.state.displayName)
                    .font(.headline)
                Spacer()
                Text(model.input == .demo ? "演示数据源 · 模拟关键点" : "摄像头")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        model.input == .demo ? Color.orange.opacity(0.25) : Color.blue.opacity(0.2),
                        in: Capsule()
                    )
            }

            HStack(spacing: 14) {
                Label("关键点 \(model.metrics.validJointCount)", systemImage: "figure.stand")
                Label(String(format: "%.0f fps", model.framesPerSecond), systemImage: "speedometer")
                if let angle = model.metrics.trunkLeanDegrees {
                    Label(String(format: "躯干角 %.0f°", angle), systemImage: "angle")
                }
                if let ratio = model.metrics.headForwardRatio {
                    Label(String(format: "头前倾 %.2f", ratio), systemImage: "arrow.left.and.right")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                Image(systemName: settings.calibration.isCalibrated ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(settings.calibration.isCalibrated ? .green : .orange)
                Text(calibrationText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private var sourceCard: some View {
        VStack(spacing: 10) {
            Picker("输入源", selection: Binding(
                get: { model.input },
                set: { newValue in
                    Task { await model.setInput(newValue, modelContext: modelContext) }
                }
            )) {
                ForEach(PoseMonitorViewModel.MonitorInput.allCases) { input in
                    Text(input.title).tag(input)
                }
            }
            .pickerStyle(.segmented)

            if model.input == .demo {
                Picker("演示场景", selection: Binding(
                    get: { model.demoScenario },
                    set: { model.setDemoScenario($0) }
                )) {
                    ForEach(DemoScenario.allCases) { scenario in
                        Text(scenario.title).tag(scenario)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                Button(model.isCalibrating ? "取消校准" : "校准当前坐姿") {
                    model.toggleCalibration()
                }
                .buttonStyle(.bordered)
                .disabled(!model.isRunning)

                Spacer()

                if model.isCalibrating {
                    Text("\(model.calibrationProgress.collectedFrames)/\(model.calibrationProgress.requiredFrames) 帧")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private var sideGuidanceCard: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "iphone")
                .font(.subheadline)
                .foregroundStyle(.blue)
            Text("侧面拍摄更准确：把手机放在身体侧面（约与坐姿同高），让耳朵、肩部与髋部同时入镜，更利于识别颈部前倾；正面视角主要识别躯干倾斜。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("camera-side-guidance")
    }

    private var calibrationCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("正在校准：请保持你认为标准的坐姿，上半身完整入镜（侧面拍摄更准确）")
                .font(.caption)
            ProgressView(value: model.calibrationProgress.fraction)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var permissionView: some View {
        switch model.authorizationStatus {
        case .denied, .restricted:
            ContentUnavailableView {
                Label("需要摄像头权限", systemImage: "camera.fill")
            } description: {
                Text("姿态监测使用前置摄像头在本机实时识别关键点，不会上传画面。")
            } actions: {
                Button("前往设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        default:
            ProgressView("正在请求摄像头权限…")
        }
    }

    private var calibrationText: String {
        if settings.calibration.isCalibrated {
            let baseline = settings.calibration.baselineTrunkLeanDegrees ?? 0
            return String(format: "已校准（基准躯干角 %.1f°）", baseline)
        }
        return "未校准 · 使用默认阈值"
    }

    private var hintText: String {
        if model.input == .demo {
            return "演示数据源仅用于体验业务流程，关键点为程序模拟，非真实识别结果"
        }
        return "建议侧面放置手机：耳朵、肩部与髋部同时入镜；画面仅在本机处理"
    }

    private var stateColor: Color {
        switch model.state {
        case .normal: .green
        case .suspect: .yellow
        case .confirmed: .red
        case .detecting: .blue
        case .noPerson: .gray
        }
    }
}
