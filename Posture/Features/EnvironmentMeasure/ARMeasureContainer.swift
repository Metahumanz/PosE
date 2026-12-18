import ARKit
import RealityKit
import SwiftUI
import UIKit

struct ARMeasureContainer: UIViewRepresentable {
    @Binding var distanceMeters: Double?
    @Binding var trackingStateText: String
    @Binding var resetToken: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        configuration.environmentTexturing = .automatic
        arView.session.delegate = context.coordinator
        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tap)

        context.coordinator.arView = arView
        context.coordinator.lastResetToken = resetToken
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.lastResetToken != resetToken {
            context.coordinator.lastResetToken = resetToken
            context.coordinator.clearMeasurement()
        }
    }
}

@MainActor
final class Coordinator: NSObject, ARSessionDelegate {
    var parent: ARMeasureContainer
    weak var arView: ARView?
    var lastResetToken = -1

    private var points: [SIMD3<Float>] = []
    private var anchors: [AnchorEntity] = []

    init(_ parent: ARMeasureContainer) {
        self.parent = parent
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let text = Self.describe(frame.camera.trackingState)
        Task { @MainActor [weak self] in
            self?.parent.trackingStateText = text
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let message = "AR 会话错误：\(error.localizedDescription)"
        Task { @MainActor [weak self] in
            self?.parent.trackingStateText = message
        }
    }

    private nonisolated static func describe(_ state: ARCamera.TrackingState) -> String {
        switch state {
        case .notAvailable:
            return "设备不支持空间追踪"
        case .normal:
            return "空间追踪正常，点击平面设置测量点"
        case .limited(let reason):
            switch reason {
            case .initializing:
                return "正在初始化空间追踪，请缓慢移动设备…"
            case .excessiveMotion:
                return "移动过快，请缓慢移动设备"
            case .insufficientFeatures:
                return "环境特征不足，请继续缓慢移动设备"
            case .relocalizing:
                return "正在恢复空间追踪…"
            @unknown default:
                return "空间追踪受限"
            }
        }
    }

    @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard let arView, recognizer.state == .ended else { return }
        let location = recognizer.location(in: arView)
        guard let result = arView.raycast(from: location, allowing: .estimatedPlane, alignment: .any).first else {
            parent.trackingStateText = "未命中平面，请对准桌面、地面或墙面重试"
            return
        }

        let worldPoint = SIMD3<Float>(
            result.worldTransform.columns.3.x,
            result.worldTransform.columns.3.y,
            result.worldTransform.columns.3.z
        )

        if points.count >= 2 {
            clearMeasurement()
        }
        points.append(worldPoint)
        addMarker(at: worldPoint, in: arView)

        if points.count == 2 {
            let start = points[0]
            let end = points[1]
            addLine(from: start, to: end, in: arView)
            let distance = simd_distance(start, end)
            parent.distanceMeters = Double(distance)
            AppSettings.shared.recordMeasurement(Double(distance))
            parent.trackingStateText = "已完成测量，点击平面可重新开始"
        }
    }

    func clearMeasurement() {
        guard let arView else { return }
        for anchor in anchors {
            arView.scene.removeAnchor(anchor)
        }
        anchors.removeAll()
        points.removeAll()
        parent.distanceMeters = nil
    }

    private func addMarker(at position: SIMD3<Float>, in arView: ARView) {
        let mesh = MeshResource.generateSphere(radius: 0.008)
        let material = SimpleMaterial(color: .systemYellow, isMetallic: false)
        let entity = ModelEntity(mesh: mesh, materials: [material])

        let anchor = AnchorEntity(world: position)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)
        anchors.append(anchor)
    }

    private func addLine(from start: SIMD3<Float>, to end: SIMD3<Float>, in arView: ARView) {
        let length = simd_distance(start, end)
        guard length > 0.001 else { return }
        let mesh = MeshResource.generateCylinder(height: length, radius: 0.003)
        let material = SimpleMaterial(color: .systemCyan, isMetallic: false)
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = (start + end) / 2
        entity.orientation = simd_quatf(
            from: SIMD3<Float>(0, 1, 0),
            to: simd_normalize(end - start)
        )

        let anchor = AnchorEntity(world: (start + end) / 2)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)
        anchors.append(anchor)
    }
}
