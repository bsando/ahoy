import SwiftUI

@main
struct AhoyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            SessionListView(monitor: appDelegate.monitor, updater: appDelegate.updater)
        } label: {
            Image(nsImage: MenuBarIcon.image(blocked: appDelegate.monitor.flaggedBlocked.count,
                                             done: appDelegate.monitor.flaggedDone.count))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(updater: appDelegate.updater)
        }
    }
}
