import SwiftUI

@main
struct AhoyApp: App {
    @State private var monitor = SessionMonitor()

    var body: some Scene {
        MenuBarExtra {
            SessionListView(monitor: monitor)
        } label: {
            Image(nsImage: MenuBarIcon.image(blocked: monitor.blocked.count, done: monitor.done.count))
        }
        .menuBarExtraStyle(.window)
    }
}
