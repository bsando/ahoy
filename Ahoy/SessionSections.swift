import SwiftUI
import AhoyCore

/// The Blocked / Done / Working lists, shared by the menu and the expanded notch pill.
struct SessionSections: View {
    let monitor: SessionMonitor
    var dark: Bool = false

    private var primary: Color { dark ? .white : .primary }
    private var secondary: Color { dark ? .white.opacity(0.6) : .secondary }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Blocked", monitor.blocked, color: Color(nsColor: MenuBarIcon.orange))
            section("Done", monitor.done, color: Color(nsColor: MenuBarIcon.green))
            section("Working", monitor.working, color: secondary)
            section("Idle", monitor.idle, color: secondary.opacity(0.4))
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ records: [SessionRecord], color: Color) -> some View {
        if !records.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(secondary)
                ForEach(records, id: \.sessionId) { record in
                    Button { Jumper.open(record, monitor: monitor) } label: { row(record, color: color) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ record: SessionRecord, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(monitor.title(for: record)).fontWeight(.medium).foregroundStyle(primary)
            if let detail = record.detail {
                Text(detail).foregroundStyle(secondary)
            }
            Spacer()
            TimelineView(.everyMinute) { context in
                Text(Elapsed.short(from: record.since, to: context.date))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(secondary)
            }
        }
        .lineLimit(1)
        .contentShape(Rectangle())
        .padding(.vertical, 3)
    }
}
