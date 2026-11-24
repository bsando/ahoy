import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = SessionMonitor()
    var notch: NotchController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchController(monitor: monitor)
    }
}
