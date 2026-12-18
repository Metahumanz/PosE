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
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(session.startedAt, format: .dateTime.month().day().hour().minute().second())
                    .font(.headline)
                Spacer()
                Text(session.source.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("时长 \(formatted(session.duration)) · 总帧 \(session.totalFrames) · 标准 \(session.standardFrames) · 疑似 \(session.suspectFrames) · 确认 \(session.confirmedFrames)")
                .font(.caption)
                .foregroundStyle(.secondary)

            if session.endedAt == nil {
                Text("会话未正常结束")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            ForEach(session.sortedEpisodes) { episode in
                HStack(spacing: 6) {
                    Text(episode.postureClass.displayName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                    Text("持续 \(formatted(episode.duration))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let peak = episode.peakAngleDegrees {
                        Text(String(format: "峰值 %.0f°", peak))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func formatted(_ duration: TimeInterval) -> String {
        if duration >= 60 {
            return String(format: "%.1f 分钟", duration / 60)
        }
        return String(format: "%.1f 秒", duration)
    }
}
