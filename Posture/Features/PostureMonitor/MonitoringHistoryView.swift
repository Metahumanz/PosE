import SwiftData
import SwiftUI

struct MonitoringHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MonitoringSessionRecord.startedAt, order: .reverse)
    private var sessions: [MonitoringSessionRecord]

    var body: some View {
        NavigationStack {
            Group {
                if sessions.isEmpty {
                    ContentUnavailableView(
                        "暂无监测记录",
                        systemImage: "list.bullet.rectangle",
                        description: Text("开始并结束一次姿态监测后，会话与异常片段会保存在本机。")
                    )
                } else {
                    List {
                        ForEach(sessions) { session in
                            SessionRow(session: session)
                        }
                    }
                }
            }
            .navigationTitle("监测记录")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

private struct SessionRow: View {
    let session: MonitoringSessionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(session.startedAt, format: .dateTime.month().day().hour().minute().second())
                    .font(.headline)
                Spacer()
                Text(session.source.displayName)
                    .font(.caption.weight(session.source.isSimulated ? .medium : .regular))
                    .foregroundStyle(session.source.isSimulated ? Color.orange : Color.secondary)
            }

            HStack(spacing: 6) {
                Text("总时长 \(formatted(session.duration))")
                if session.confirmedEpisodeCount > 0 {
                    Text("·")
                    Text("确认异常 \(session.confirmedEpisodeCount) 次")
                        .foregroundStyle(.red)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: 4),
                spacing: 6
            ) {
                durationTile("标准", seconds: session.standardSeconds)
                durationTile("疑似", seconds: session.suspectSeconds)
                durationTile("确认", seconds: session.confirmedSeconds, highlightAbnormal: true)
                durationTile("无人/检测", seconds: session.noPersonSeconds)
            }

            if session.endedAt == nil {
                Label("会话未正常结束", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            if !session.sortedEpisodes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(session.sortedEpisodes) { episode in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(.red)
                                .frame(width: 6, height: 6)
                            Text(episode.postureClass.displayName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                            Text("持续 \(formatted(episode.duration))")
                                .font(.caption.monospacedDigit())
                            Spacer(minLength: 6)
                            Text(episode.peakSummaryText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("monitor-episode-row")
                    }
                }
                .padding(8)
                .background(Color.red.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.vertical, 4)
    }

    private func durationTile(_ title: String, seconds: TimeInterval, highlightAbnormal: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(formatted(seconds))
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(highlightAbnormal && seconds > 0 ? .red : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 8))
    }

    private func formatted(_ duration: TimeInterval) -> String {
        if duration >= 60 {
            return String(format: "%.1f 分钟", duration / 60)
        }
        return String(format: "%.1f 秒", duration)
    }
}
