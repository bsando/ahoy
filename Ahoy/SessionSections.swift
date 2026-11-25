import SwiftUI
import AhoyCore

/// The Blocked / Done / Working lists, shared by the menu and the expanded notch pill.
struct SessionSections: View {
    let monitor: SessionMonitor
    var dark: Bool = false
    @AppStorage(AhoySettings.showElapsedKey) private var showElapsed = true

    private var primary: Color { dark ? .white : .primary }
    private var secondary: Color { dark ? .white.opacity(0.6) : .secondary }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Blocked", monitor.blocked, color: Color(nsColor: MenuBarIcon.orange))
            section("Done", monitor.done, color: Color(nsColor: MenuBarIcon.green))
            section("Working", monitor.visibleWorking, color: Color(nsColor: MenuBarIcon.blue), breathing: true)
            section("Idle", monitor.visibleIdle, color: secondary.opacity(0.4))
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ records: [SessionRecord], color: Color, breathing: Bool = false) -> some View {
        if !records.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(secondary)
                ForEach(records, id: \.sessionId) { record in
                    Button { Jumper.open(record, monitor: monitor) } label: { row(record, color: color, breathing: breathing) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ record: SessionRecord, color: Color, breathing: Bool) -> some View {
        HStack(spacing: 8) {
            if breathing {
                BreathingDot(color: color)
            } else {
                Circle().fill(color).frame(width: 7, height: 7)
            }
            Text(monitor.title(for: record)).fontWeight(.medium).foregroundStyle(primary)
            if let detail = record.detail {
                Text(detail).foregroundStyle(secondary)
            }
            Spacer()
            if showElapsed {
                TimelineView(.everyMinute) { context in
                    Text(Elapsed.short(from: record.since, to: context.date))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(secondary)
                }
            }
        }
        .lineLimit(1)
        .contentShape(Rectangle())
        .padding(.vertical, 3)
    }
}

/// A working session's dot: a slow glow, calmer than the blocked pulse.
struct BreathingDot: View {
    let color: Color
    @State private var inhale = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .shadow(color: color.opacity(inhale ? 0.9 : 0), radius: inhale ? 4 : 0)
            .scaleEffect(inhale ? 1.15 : 0.9)
            .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever()) { inhale = true } }
    }
}
