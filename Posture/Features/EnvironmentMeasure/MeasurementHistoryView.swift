import SwiftData
import SwiftUI
import simd

struct MeasurementHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MeasurementRecord.createdAt, order: .reverse)
    private var records: [MeasurementRecord]

    var body: some View {
        NavigationStack {
            Group {
                if records.isEmpty {
                    ContentUnavailableView(
                        "暂无测量记录",
                        systemImage: "ruler",
                        description: Text("完成一次测量并点击“保存记录”后，记录会保存在本机。")
                    )
                } else {
                    List {
                        ForEach(records) { record in
                            NavigationLink {
                                MeasurementRecordDetailView(record: record)
                            } label: {
                                MeasurementRecordRow(record: record)
                            }
                            .accessibilityIdentifier("measurement-record-row")
                        }
                    }
                }
            }
            .navigationTitle("测量记录")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

private struct MeasurementRecordRow: View {
    let record: MeasurementRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Label(record.item.title, systemImage: record.item.icon)
                    .font(.headline)
                Spacer()
                Text(record.valueMeters != nil ? record.formattedValue : "基准点")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.blue)
            }
            Text("记录于 \(record.createdAt.formatted(.dateTime.month().day().hour().minute())) · \(record.source.shortDisplayName)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(record.item.pointPathLabel)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct MeasurementRecordDetailView: View {
    let record: MeasurementRecord

    var body: some View {
        List {
            Section("测量结果") {
                LabeledContent("项目", value: record.item.title)
                LabeledContent("结果", value: record.valueMeters != nil ? record.formattedValue : "已记录基准点")
            }

            Section("记录信息") {
                LabeledContent("点位", value: record.item.pointPathLabel)
                LabeledContent("来源", value: record.source.displayName)
                LabeledContent(
                    "记录时间",
                    value: record.createdAt.formatted(.dateTime.year().month().day().hour().minute().second())
                )
            }

            Section {
                LabeledContent("起点", value: coordinate(record.startPoint))
                if let end = record.endPoint {
                    LabeledContent("终点", value: coordinate(end))
                }
                Text("世界坐标仅用于记录本次测量时的空间位置，不参与跨会话比较。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("空间坐标（仅本次记录）")
            }
        }
        .navigationTitle(record.item.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("measurement-record-detail")
    }

    private func coordinate(_ point: SIMD3<Float>) -> String {
        String(format: "(%.2f, %.2f, %.2f) 米", point.x, point.y, point.z)
    }
}
