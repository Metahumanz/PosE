import SwiftUI
import simd

/// 照片模拟空间视图：真实办公环境照片 + 照片锚点对应的模拟测点，保留点选、连线与结果反馈（非真实 AR 测量）。
struct SimulatedSpaceView: View {
    let selectedPoints: [SIMD3<Float>]
    var isDimmed: Bool = false
    let onTapPoint: (SimulatedSpacePoint) -> Void

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let photoRect = photoRect(in: size)
            ZStack {
                Color.black

                Image("OfficeScenePhoto")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .blur(radius: 18)
                    .opacity(0.45)

                Image("OfficeScenePhoto")
                    .resizable()
                    .frame(width: photoRect.width, height: photoRect.height)
                    .clipped()
                    .position(x: photoRect.midX, y: photoRect.midY)

                Canvas { context, _ in
                    drawSelection(context: &context, photoRect: photoRect)
                }

                ForEach(SimulatedSpace.points) { point in
                    let projected = viewPoint(point.photoAnchor, in: photoRect)
                    let isSelected = selectedPoints.contains {
                        simd_distance($0, point.position) < 0.001
                    }
                    Button {
                        onTapPoint(point)
                    } label: {
                        VStack(spacing: 2) {
                            Circle()
                                .fill(isSelected ? Color.green : Color.orange)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                                .shadow(radius: 2)
                            Text(point.label)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .frame(width: 76, height: 48, alignment: .top)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .opacity(isDimmed ? 0.55 : 1)
                    .position(
                        x: min(max(projected.x, 40), max(size.width - 40, 40)),
                        y: min(max(projected.y + 15, 26), max(size.height - 26, 26))
                    )
                    .accessibilityIdentifier("space-point-\(point.id)")
                    .accessibilityLabel(point.label)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func photoRect(in size: CGSize) -> CGRect {
        let aspect = SimulatedSpace.photoAspect
        let scale = min(size.width / aspect, size.height)
        let width = aspect * scale
        let height = scale
        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height
        )
    }

    private func viewPoint(_ anchor: CGPoint, in photoRect: CGRect) -> CGPoint {
        CGPoint(
            x: photoRect.minX + anchor.x * photoRect.width,
            y: photoRect.minY + anchor.y * photoRect.height
        )
    }

    private func drawSelection(context: inout GraphicsContext, photoRect: CGRect) {
        let anchors = selectedPoints
            .compactMap { SimulatedSpace.point(at: $0)?.photoAnchor }
            .map { viewPoint($0, in: photoRect) }
        guard !anchors.isEmpty else { return }
        if anchors.count >= 2 {
            var line = Path()
            line.move(to: anchors[0])
            line.addLine(to: anchors[1])
            context.stroke(line, with: .color(.cyan), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        for projected in anchors {
            let rect = CGRect(x: projected.x - 7, y: projected.y - 7, width: 14, height: 14)
            context.fill(Path(ellipseIn: rect), with: .color(.cyan.opacity(0.9)))
        }
    }
}
