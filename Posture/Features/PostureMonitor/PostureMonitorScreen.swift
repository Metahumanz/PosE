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
    @State private var showDiagnostics = false
    @State private var showSavedBanner = false

    var body: some View {
        NavigationStack {
            ZStack {
                backdrop

                PoseOverlayView(
                    frame: model.currentFrame,
                    isMirrored: model.input == .camera && model.isFrontCamera,
                    verticalOffset: model.input == .demo ? 130 : 0,
                    mapping: model.input == .sceneReplay ? .fit : .fill
                )
                .ignoresSafeArea()

                if model.input == .camera && model.authorizationStatus != .authorized {
                    permissionView
                } else {
                    monitorOverlay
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
                    .accessibilityIdentifier("monitor-history")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(model.isRunning ? "结束" : "开始") {
                        Task {
                            if model.isRunning {
                                stopMonitoring()
                            } else {
                                await startMonitoring()
                            }
                        }
                    }
                    .accessibilityIdentifier("monitor-toggle")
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
        .task(id: showSavedBanner) {
            guard showSavedBanner else { return }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy(duration: 0.25)) {
                showSavedBanner = false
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
                await startMonitoring()
            case .stop:
                stopMonitoring()
            }
        }
    }

    private func startMonitoring() async {
        withAnimation(.snappy(duration: 0.2)) {
            showSavedBanner = false
        }
        await model.start(modelContext: modelContext)
    }

    private func stopMonitoring() {
        guard model.isRunning else { return }
        let saved = model.stop()
        withAnimation(.snappy(duration: 0.25)) {
            showSavedBanner = saved
        }
    }

    @ViewBuilder
    private var backdrop: some View {
        if model.input == .camera,
           model.authorizationStatus == .authorized,
           let session = model.cameraSession {
            CameraPreviewView(session: session)
                .ignoresSafeArea()
        } else if model.input == .sceneReplay {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.systemIndigo).opacity(0.32),
                        Color.black.opacity(0.94),
                        Color(.systemTeal).opacity(0.24)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                if let player = model.replayPlayer {
                    ReplayVideoView(player: player)
                }
                LinearGradient(
                    colors: [
                        Color(.systemBackground).opacity(0.94),
                        Color(.systemBackground).opacity(0.72),
                        Color(.systemBackground).opacity(0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 150)
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
            }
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

    private var monitorOverlay: some View {
        VStack(spacing: 8) {
            statusBar
            if showSavedBanner {
                savedBanner
            } else if let saveError = model.saveErrorMessage {
                saveErrorBanner(saveError)
            }
            Spacer(minLength: 0)
            if let error = model.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            bottomControls
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var statusBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(statusTitle)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityIdentifier("monitor-status-title")
                Spacer(minLength: 8)
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        showDiagnostics.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("诊断")
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(showDiagnostics ? 180 : 0))
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemFill), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("monitor-diagnostics-toggle")
            }

            HStack(spacing: 6) {
                Image(systemName: calibrationIcon)
                    .font(.caption)
                    .foregroundStyle(calibrationColor)
                Text(calibrationSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("monitor-calibration-state")
                Spacer(minLength: 8)
                if model.input == .demo {
                    sourceBadge("合成骨架 · 模拟关键点", identifier: "monitor-demo-badge")
                } else if model.input == .sceneReplay {
                    sourceBadge("场景回放 · 演示视频", identifier: "monitor-replay-badge")
                }
            }

            if let unassessedNote, !statusTitle.contains("未评估") {
                Label(unassessedNote, systemImage: "questionmark.circle")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("monitor-unassessed-note")
            }

            if showDiagnostics {
                diagnosticsGrid
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func sourceBadge(_ title: String, identifier: String) -> some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(.orange)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.orange.opacity(0.18), in: Capsule())
            .accessibilityIdentifier(identifier)
    }

    private var diagnosticsGrid: some View {
        let hasBody = model.isRunning && model.metrics.validJointCount > 0
        let trunkValue = hasBody
            ? model.metrics.trunkLeanDegrees.map { String(format: "%.0f°", $0) } ?? "未评估"
            : "—"
        let headValue = hasBody
            ? model.metrics.headForwardRatio.map { String(format: "%.2f", $0) } ?? "未评估"
            : "—"
        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            spacing: 6
        ) {
            diagnosticItem(title: "关键点", value: hasBody ? "\(model.metrics.validJointCount)" : "—")
            diagnosticItem(
                title: "处理帧率",
                value: hasBody && model.framesPerSecond > 0
                    ? String(format: "%.0f fps", model.framesPerSecond)
                    : "—"
            )
            diagnosticItem(title: "躯干角", value: trunkValue)
            diagnosticItem(title: "头前倾比", value: headValue)
        }
        .padding(.top, 2)
        .accessibilityIdentifier("monitor-diagnostics")
    }

    private var unassessedNote: String? {
        guard model.isRunning, model.metrics.validJointCount > 0 else { return nil }
        return model.metrics.unassessedMetricsDescription
    }

    private func diagnosticItem(title: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value)
                .font(.caption.monospacedDigit().weight(.medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 8))
    }

    private var savedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("本次会话已保存")
                .font(.footnote.weight(.medium))
            Spacer(minLength: 8)
            Button("查看记录") {
                showSavedBanner = false
                showHistory = true
            }
            .font(.footnote.weight(.semibold))
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
            .accessibilityIdentifier("monitor-saved-history")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityIdentifier("monitor-saved-banner")
    }

    private func saveErrorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityIdentifier("monitor-save-error")
    }

    private var bottomControls: some View {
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

            switch model.input {
            case .sceneReplay:
                HStack(spacing: 8) {
                    Menu {
                        Picker("回放场景", selection: Binding(
                            get: { model.replayScene },
                            set: { scene in
                                Task { await model.setReplayScene(scene, modelContext: modelContext) }
                            }
                        )) {
                            ForEach(ReplaySceneCatalog.all) { scene in
                                Text(scene.title).tag(scene)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("场景：\(model.replayScene.title)")
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color(.secondarySystemFill), in: Capsule())
                    }
                    .tint(.primary)
                    .accessibilityIdentifier("monitor-replay-scene")
                    Spacer(minLength: 0)
                    calibrationButton
                }
                Text("真实连续动作 · macOS Vision 关键点；复用正式校准、分类与提醒，记录计入模拟演示")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("replay-guidance")
            case .demo:
                HStack(spacing: 8) {
                    Menu {
                        Picker("演示场景", selection: Binding(
                            get: { model.demoScenario },
                            set: { model.setDemoScenario($0) }
                        )) {
                            ForEach(DemoScenario.allCases) { scenario in
                                Text(scenario.title).tag(scenario)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("场景：\(model.demoScenario.title)")
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color(.secondarySystemFill), in: Capsule())
                    }
                    .tint(.primary)
                    .accessibilityIdentifier("monitor-demo-scenario")
                    Spacer(minLength: 0)
                    calibrationButton
                }
            case .camera:
                Label("视角：侧面可评估头颈前倾与躯干倾斜（髋部需入镜）；斜侧面可评估头颈前倾，髋部入镜时兼顾躯干；正面以躯干倾斜为主，头颈前倾建议用侧面或斜侧面。画面仅在本机处理。", systemImage: "iphone")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("camera-side-guidance")
                HStack {
                    Spacer(minLength: 0)
                    calibrationButton
                }
            }

            if model.isCalibrating {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: model.calibrationProgress.fraction)
                    Text("请保持标准坐姿：头肩入镜校准头颈，髋部入镜同时校准躯干")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var calibrationButton: some View {
        Button {
            model.toggleCalibration()
        } label: {
            Label(model.isCalibrating ? "取消校准" : "校准当前坐姿", systemImage: model.isCalibrating ? "xmark" : "scope")
                .font(.footnote.weight(.medium))
        }
        .buttonStyle(.bordered)
        .tint(model.isCalibrating ? .orange : .blue)
        .disabled(!model.isRunning)
        .accessibilityIdentifier("monitor-calibration-button")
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

    private var statusTitle: String {
        if model.isCalibrating { return "校准中" }
        if !model.isRunning { return "未开始监测" }
        return model.state.displayName
    }

    private var statusColor: Color {
        if model.isCalibrating { return .blue }
        if !model.isRunning { return .gray }
        switch model.state {
        case .normal: return .green
        case .partialNormal: return .teal
        case .suspect: return .yellow
        case .confirmed: return .red
        case .detecting: return .blue
        case .noPerson: return .gray
        }
    }

    private var calibrationSummary: String {
        if model.isCalibrating {
            return "正在校准 · \(model.calibrationProgress.collectedFrames)/\(model.calibrationProgress.requiredFrames) 帧"
        }
        if settings.calibration.isCalibrated {
            switch settings.calibration.calibrationScope {
            case .headOnly: return "已校准 · 仅头颈"
            case .trunkOnly: return "已校准 · 仅躯干"
            default: return "已校准"
            }
        }
        return "未校准 · 使用默认阈值"
    }

    private var calibrationIcon: String {
        if model.isCalibrating { return "scope" }
        return settings.calibration.isCalibrated ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
    }

    private var calibrationColor: Color {
        if model.isCalibrating { return .blue }
        return settings.calibration.isCalibrated ? .green : .orange
    }
}
