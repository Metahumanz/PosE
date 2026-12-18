import ARKit
import SwiftUI

struct EnvironmentMeasureScreen: View {
    @State private var distanceMeters: Double?
    @State private var trackingStateText = "正在启动 AR 会话…"
    @State private var resetToken = 0

    var body: some View {
        Group {
            if ARWorldTrackingConfiguration.isSupported {
                ZStack {
                    ARMeasureContainer(
                        distanceMeters: $distanceMeters,
                        trackingStateText: $trackingStateText,
                        resetToken: $resetToken
                    )
                    .ignoresSafeArea()

                    VStack(spacing: 12) {
                        Text(trackingStateText)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: Capsule())

                        Spacer()

                        measurementCard
                    }
                    .padding(16)
                }
            } else {
                ContentUnavailableView(
                    "此设备不支持 ARKit 空间追踪",
                    systemImage: "arkit",
                    description: Text("请在 iPhone 真机上验证两点距离测量。")
                )
            }
        }
    }

    private var measurementCard: some View {
        VStack(spacing: 10) {
            if let distance = distanceMeters {
                Text(String(format: "%.1f 厘米", distance * 100))
                    .font(.largeTitle.monospacedDigit().bold())
                Text("点击两个表面点即可测量其直线距离")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("重新测量") {
                    distanceMeters = nil
                    resetToken += 1
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("点击平面设置第一个点，再点击第二个点")
                    .font(.subheadline)
                Text("可测量桌面、座椅、显示器之间的相对距离")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("重新测量") {
                    resetToken += 1
                }
                .buttonStyle(.bordered)
                .disabled(resetToken == 0 && distanceMeters == nil)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
