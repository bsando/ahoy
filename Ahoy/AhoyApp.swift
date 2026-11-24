import SwiftUI

@main
struct AhoyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            SessionListView(monitor: appDelegate.monitor)
        } label: {
            Image(nsImage: MenuBarIcon.image(blocked: appDelegate.monitor.blocked.count,
                                             done: appDelegate.monitor.done.count))
        }
        .menuBarExtraStyle(.window)
    }
}
