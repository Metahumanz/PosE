import ARKit
import SwiftData
import SwiftUI

struct EnvironmentMeasureScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @State private var model = EnvironmentMeasureViewModel()
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            ZStack {
                background

                VStack(spacing: 10) {
                    topControls
                    itemPicker
                    if let item = model.selectedItem {
                        Text(item.instruction)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                    }
                    sceneArea
                    resultCard
                }
                .padding(.bottom, 8)
            }
            .navigationTitle("环境测量")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showHistory = true
                    } label: {
                        Label("记录", systemImage: "list.bullet.rectangle")
                    }
                    .accessibilityIdentifier("measure-history")
                }
            }
            .sheet(isPresented: $showHistory) {
                MeasurementHistoryView()
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        if model.mode == .ar && model.arSupported {
            ARMeasureContainer(
                points: model.points,
                onTap: { model.addPoint($0) },
                onTrackingStateChange: { model.updateTrackingState($0) }
            )
            .ignoresSafeArea()
        } else {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
        }
    }

    private var topControls: some View {
        VStack(spacing: 6) {
            if model.arSupported {
                Picker("测量来源", selection: Binding(
                    get: { model.mode },
                    set: { model.setMode($0) }
                )) {
                    ForEach(EnvironmentMeasureViewModel.MeasureMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("measure-mode-picker")

                if model.mode == .ar {
                    Text(model.trackingStateText)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                } else {
                    simulatedSourceBadge
                }
            } else {
                simulatedSourceBadge
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var simulatedSourceBadge: some View {
        Label("真实办公照片 + 模拟测点 · 非真实 AR 测量", systemImage: "photo")
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.orange.opacity(0.2), in: Capsule())
            .accessibilityIdentifier("simulated-source-badge")
    }

    private var itemPicker: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(Array(MeasureItem.allCases.prefix(3))) { item in
                    itemChip(item)
                }
            }
            HStack(spacing: 6) {
                ForEach(Array(MeasureItem.allCases.dropFirst(3))) { item in
                    itemChip(item)
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func itemChip(_ item: MeasureItem) -> some View {
        let isSelected = model.selectedItem == item
        return Button {
            model.selectItem(item)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: item.icon)
                    .font(.caption)
                Text(item.title)
                    .font(.caption.weight(.medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isSelected ? 0 : 0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("measure-item-\(item.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var sceneArea: some View {
        if model.mode == .ar {
            if model.arSupported {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView(
                    "此设备不支持 ARKit 空间追踪",
                    systemImage: "arkit",
                    description: Text("请切换到“模拟空间”体验测量流程；真实 AR 测量需在支持 ARKit 的 iPhone 真机上验证。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            SimulatedSpaceView(
                selectedPoints: model.points,
                isDimmed: model.selectedItem == nil,
                onTapPoint: { model.addPoint($0.position) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 12)
        }
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let error = model.errorMessage {
                HStack(spacing: 4) {
                    Image(systemName: "info.circle.fill")
                    Text(error)
                        .accessibilityIdentifier("measure-error")
                }
                .font(.caption)
                .foregroundStyle(.red)
            }

            if let item = model.selectedItem {
                if let outcome = model.outcome {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.subheadline.weight(.medium))
                        Text(outcome.valueMeters != nil ? MeasurementCalculator.formattedCentimeters(outcome.valueMeters) : "已记录地面基准点")
                            .font(.largeTitle.monospacedDigit().bold())
                            .foregroundStyle(.blue)
                            .accessibilityIdentifier("measure-result")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let saved = model.savedMessage {
                        Label(saved, systemImage: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .accessibilityIdentifier("measure-saved")
                    }

                    actionButtons(primaryTitle: model.isSaved ? "已保存" : "保存记录", primaryEnabled: !model.isSaved) {
                        model.save(modelContext: modelContext, settings: settings)
                    }
                } else {
                    Text(
                        model.mode == .simulated
                            ? "已选 \(model.points.count)/\(item.requiredPoints) 个模拟测点，继续点击照片中的测点"
                            : "已选 \(model.points.count)/\(item.requiredPoints) 个点，继续点击场景中的测点"
                    )
                        .font(.subheadline)
                        .accessibilityIdentifier("measure-progress")
                    actionButtons(primaryTitle: nil, primaryEnabled: false, primaryAction: {})
                }
            } else {
                Text("请选择要测量的项目")
                    .font(.subheadline.weight(.medium))
                Text(
                    model.mode == .simulated
                        ? "手动选择测量项目后，在真实办公照片中依次点击模拟测点：高度按竖直差值计算，坐姿到显示器的距离按水平面计算。"
                        : "手动选择测量项目后在场景中依次点击测点：高度按竖直差值计算，坐姿到显示器的距离按水平面计算。"
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 12)
    }

    private func actionButtons(
        primaryTitle: String?,
        primaryEnabled: Bool,
        primaryAction: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            if let primaryTitle {
                Button(primaryTitle, action: primaryAction)
                    .buttonStyle(MeasurePrimaryButtonStyle(isEnabled: primaryEnabled))
                    .disabled(!primaryEnabled)
                    .accessibilityIdentifier("measure-save")
            }
            Button("重新测量") {
                model.retry()
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .disabled(model.selectedItem == nil || (model.points.isEmpty && model.outcome == nil))
            .accessibilityIdentifier("measure-retry")
            Button("取消") {
                model.cancel()
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .accessibilityIdentifier("measure-cancel")
            Spacer()
        }
    }
}

private struct MeasurePrimaryButtonStyle: ButtonStyle {
    let isEnabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isEnabled ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
