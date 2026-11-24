import SwiftUI
import AhoyCore

struct SessionListView: View {
    let monitor: SessionMonitor
    @State private var hookStatus = HookSetup.status()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if monitor.blocked.isEmpty && monitor.done.isEmpty && monitor.working.isEmpty && monitor.idle.isEmpty {
                Text("No Claude Code sessions yet")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            }
            SessionSections(monitor: monitor)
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
}
