import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = SessionMonitor()
    let updater = Updater()
    var notch: NotchController?
    private var focus: FocusWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchController(monitor: monitor)
        focus = FocusWatcher(monitor: monitor)
    }
}
