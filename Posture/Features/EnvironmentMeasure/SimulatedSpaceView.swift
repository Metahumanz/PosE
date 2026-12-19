import SwiftUI
import simd

/// 模拟空间数据源视图：用示意场景与可点选模拟点演示完整测量流程（非真实 AR 测量）。
struct SimulatedSpaceView: View {
    let selectedPoints: [SIMD3<Float>]
    var isDimmed: Bool = false
    let onTapPoint: (SimulatedSpacePoint) -> Void

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                Canvas { context, canvasSize in
                    drawScene(context: &context, size: canvasSize)
                    drawSelection(context: &context, size: canvasSize)
                }

                ForEach(SimulatedSpace.points) { point in
                    let projected = project(point.position, in: size)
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
                        .frame(width: 70, height: 48, alignment: .top)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .opacity(isDimmed ? 0.55 : 1)
                    .position(x: projected.x, y: projected.y + 15)
                    .accessibilityIdentifier("space-point-\(point.id)")
                    .accessibilityLabel(point.label)
                }
            }
        }
    }

    private func project(_ position: SIMD3<Float>, in size: CGSize) -> CGPoint {
        let insetX: CGFloat = 40
        let insetTop: CGFloat = 34
        let insetBottom: CGFloat = 34
        let usableWidth = max(size.width - insetX * 2, 1)
        let usableHeight = max(size.height - insetTop - insetBottom, 1)
        let nx = CGFloat(min(max(position.x / SimulatedSpace.maxX, 0), 1))
        let ny = CGFloat(min(max(position.y / SimulatedSpace.maxY, 0), 1))
        return CGPoint(
            x: insetX + nx * usableWidth,
            y: insetTop + (1 - ny) * usableHeight
        )
    }

    private func drawScene(context: inout GraphicsContext, size: CGSize) {
        let ink = Color.primary.opacity(0.55)
        let furniture = Color.blue.opacity(0.6)
        let groundY = project(SIMD3<Float>(0, 0, 0), in: size).y

        // 地面
        var floor = Path()
        floor.move(to: CGPoint(x: 12, y: groundY))
        floor.addLine(to: CGPoint(x: size.width - 12, y: groundY))
        context.stroke(floor, with: .color(ink), style: StrokeStyle(lineWidth: 2))

        // 椅子（椅面、靠背、椅腿）
        let chairTop = project(SIMD3<Float>(0.05, 0.45, 0), in: size)
        let chairFront = project(SIMD3<Float>(0.35, 0.45, 0), in: size)
        let chairBackTop = project(SIMD3<Float>(0.05, 0.88, 0), in: size)
        let chairLegFront = project(SIMD3<Float>(0.32, 0, 0), in: size)
        let chairLegBack = project(SIMD3<Float>(0.08, 0, 0), in: size)
        var chair = Path()
        chair.move(to: chairTop)
        chair.addLine(to: chairFront)
        chair.move(to: chairTop)
        chair.addLine(to: chairBackTop)
        chair.move(to: CGPoint(x: chairFront.x - 6, y: chairFront.y))
        chair.addLine(to: chairLegFront)
        chair.move(to: CGPoint(x: chairTop.x + 4, y: chairTop.y))
        chair.addLine(to: chairLegBack)
        context.stroke(chair, with: .color(ink), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        // 桌子
        let deskTopLeft = project(SIMD3<Float>(0.58, 0.76, 0), in: size)
        let deskTopRight = project(SIMD3<Float>(0.96, 0.76, 0), in: size)
        let deskBottomLeft = project(SIMD3<Float>(0.58, 0.74, 0), in: size)
        let deskBottomRight = project(SIMD3<Float>(0.96, 0.74, 0), in: size)
        let deskLegLeftTop = project(SIMD3<Float>(0.62, 0.74, 0), in: size)
        let deskLegLeftBottom = project(SIMD3<Float>(0.62, 0, 0), in: size)
        let deskLegRightTop = project(SIMD3<Float>(0.93, 0.74, 0), in: size)
        let deskLegRightBottom = project(SIMD3<Float>(0.93, 0, 0), in: size)
        var desk = Path()
        desk.move(to: deskTopLeft)
        desk.addLine(to: deskTopRight)
        desk.addLine(to: deskBottomRight)
        desk.addLine(to: deskBottomLeft)
        desk.closeSubpath()
        desk.move(to: deskLegLeftTop)
        desk.addLine(to: deskLegLeftBottom)
        desk.move(to: deskLegRightTop)
        desk.addLine(to: deskLegRightBottom)
        context.stroke(desk, with: .color(furniture), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))

        // 显示器
        let monitorTL = project(SIMD3<Float>(0.79, 1.17, 0), in: size)
        let monitorBR = project(SIMD3<Float>(0.91, 0.89, 0), in: size)
        let monitorRect = CGRect(
            x: monitorTL.x,
            y: monitorTL.y,
            width: monitorBR.x - monitorTL.x,
            height: monitorBR.y - monitorTL.y
        )
        context.stroke(
            Path(roundedRect: monitorRect, cornerRadius: 4),
            with: .color(furniture),
            style: StrokeStyle(lineWidth: 2.5)
        )
        let standTop = project(SIMD3<Float>(0.85, 0.89, 0), in: size)
        let standBottom = project(SIMD3<Float>(0.85, 0.76, 0), in: size)
        var stand = Path()
        stand.move(to: standTop)
        stand.addLine(to: standBottom)
        context.stroke(stand, with: .color(furniture), style: StrokeStyle(lineWidth: 2.5))
    }

    private func drawSelection(context: inout GraphicsContext, size: CGSize) {
        guard !selectedPoints.isEmpty else { return }
        if selectedPoints.count >= 2 {
            let start = project(selectedPoints[0], in: size)
            let end = project(selectedPoints[1], in: size)
            var line = Path()
            line.move(to: start)
            line.addLine(to: end)
            context.stroke(line, with: .color(.cyan), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        for point in selectedPoints {
            let projected = project(point, in: size)
            let rect = CGRect(x: projected.x - 6, y: projected.y - 6, width: 12, height: 12)
            context.fill(Path(ellipseIn: rect), with: .color(.cyan.opacity(0.85)))
        }
    }
}
