import SwiftUI
import AhoyCore

struct SessionListView: View {
    let monitor: SessionMonitor
    let updater: Updater
    @State private var hookStatus = HookSetup.status()
    @AppStorage("settingsTab") private var settingsTab = "general"
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if monitor.isEmpty {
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
        .frame(width: 320)
        .onAppear { hookStatus = HookSetup.status() }
        // Marked seen on close, not open, so the done sessions are visible while the list is up.
        .onDisappear { monitor.markAllDoneSeen() }
    }

    @ViewBuilder
    private var footer: some View {
        if hookStatus != .installed {
            HStack {
                Label(hookStatus == .notInstalled ? "Hooks not installed" : "Hooks point at a moved app",
                      systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Color(nsColor: MenuBarIcon.orange))
                Spacer()
                Button("Open Settings") { showSettings(tab: "claudeCode") }
            }
            .font(.callout)
        }
        HStack {
            Button("Settings…") { showSettings() }
            Button("Check for Updates…") {
                NSApp.activate()
                updater.checkForUpdates()
            }
            .disabled(!updater.canCheckForUpdates)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .font(.callout)
    }

    /// Ahoy has no Dock icon, so it must come forward itself or the window opens behind other apps.
    private func showSettings(tab: String? = nil) {
        if let tab { settingsTab = tab }
        NSApp.activate()
        openSettings()
    }
}
