import AVFoundation
import SwiftUI

struct PostureMonitorScreen: View {
    @State private var model = PoseMonitorViewModel()
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            switch model.authorizationStatus {
            case .authorized:
                CameraPreviewView(session: model.session)
                    .ignoresSafeArea()
                PoseOverlayView(
                    detection: model.detection,
                    imageAspect: model.imageAspect,
                    isMirrored: model.isFrontCamera
                )
                .ignoresSafeArea()
                statusPanel
            case .denied, .restricted:
                permissionDeniedView
            case .notDetermined:
                ProgressView("正在请求摄像头权限…")
            @unknown default:
                permissionDeniedView
            }
        }
        .task { await model.start() }
        .onDisappear { model.stop() }
    }

    private var statusPanel: some View {
        VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(stateColor)
                        .frame(width: 10, height: 10)
                    Text(model.analysis.state.displayName)
                        .font(.headline)
                }
                HStack(spacing: 16) {
                    Label("关键点 \(model.jointCount)", systemImage: "figure.stand")
                    Label(String(format: "%.0f fps", model.framesPerSecond), systemImage: "speedometer")
                    if let angle = model.analysis.trunkAngleDegrees {
                        Label(String(format: "躯干角 %.0f°", angle), systemImage: "angle")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                if let error = model.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

            Spacer()

            Text("请将手机放在身前或侧面，保持上半身完整入镜；画面仅在本机处理")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var stateColor: Color {
        switch model.analysis.state {
        case .good: .green
        case .leaning: .orange
        case .detecting: .yellow
        case .noPerson: .gray
        }
    }

    private var permissionDeniedView: some View {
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
    }
}
