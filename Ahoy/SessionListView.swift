import SwiftUI
import AhoyCore

struct SessionListView: View {
    let monitor: SessionMonitor
    @State private var hookStatus = HookSetup.status()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if monitor.blocked.isEmpty && monitor.done.isEmpty && monitor.working.isEmpty {
                Text("No Claude Code sessions yet")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            }
            section("Blocked", monitor.blocked, color: Color(nsColor: MenuBarIcon.orange))
            section("Done", monitor.done, color: Color(nsColor: MenuBarIcon.green))
            section("Working", monitor.working, color: .secondary)
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 300)
        .onAppear { hookStatus = HookSetup.status() }
        // Marked seen on close, not open, so the done sessions are visible while the list is up.
        .onDisappear { monitor.markAllDoneSeen() }
    }

    @ViewBuilder
    private func section(_ title: String, _ records: [SessionRecord], color: Color) -> some View {
        if !records.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(records, id: \.sessionId) { record in
                    Button { open(record) } label: { row(record, color: color) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ record: SessionRecord, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(record.project).fontWeight(.medium)
            if let detail = record.detail {
                Text(detail).foregroundStyle(.secondary)
            }
            Spacer()
            Text(record.since, style: .relative)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private var footer: some View {
        HStack {
            switch hookStatus {
            case .installed:
                Label("Hooks installed", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                Spacer()
                Button("Uninstall") { HookSetup.uninstall(); hookStatus = HookSetup.status() }
            case .notInstalled:
                Button("Install hooks…") { HookSetup.install(); hookStatus = HookSetup.status() }
                Spacer()
            case .stale:
                Label("Hooks point at a moved app", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Color(nsColor: MenuBarIcon.orange))
                Spacer()
                Button("Repair") { HookSetup.install(); hookStatus = HookSetup.status() }
            }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .font(.callout)
    }

    private func open(_ record: SessionRecord) {
        monitor.markSeen(record.sessionId)
        // Placeholder until jump-to-session (plan 2): the desktop app's own waiting list.
        if record.host.entrypoint == "claude-desktop", let url = URL(string: "claude://code/needs-input") {
            NSWorkspace.shared.open(url)
        }
    }
}
