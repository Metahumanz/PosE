import SwiftData
import SwiftUI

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
                            MeasurementRecordRow(record: record)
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
            HStack {
                Label(record.item.title, systemImage: record.item.icon)
                    .font(.headline)
                Spacer()
                Text(record.valueMeters != nil ? record.formattedValue : "基准点")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.blue)
            }
            HStack(spacing: 6) {
                Text(record.source.displayName)
                Text("·")
                Text(record.createdAt, format: .dateTime.month().day().hour().minute().second())
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(pointSummary)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityIdentifier("measurement-record-row")
    }

    private var pointSummary: String {
        let start = record.startPoint
        if let end = record.endPoint {
            return String(
                format: "起点 (%.2f, %.2f, %.2f) → 终点 (%.2f, %.2f, %.2f) 米",
                start.x, start.y, start.z, end.x, end.y, end.z
            )
        }
        return String(format: "基准点 (%.2f, %.2f, %.2f) 米", start.x, start.y, start.z)
    }
}
