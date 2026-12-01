import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = SessionMonitor(demo: UserDefaults.standard.bool(forKey: "AhoyDemo"))
    let updater = Updater()
    var notch: NotchController?
    private var focus: FocusWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchController(monitor: monitor)
        focus = FocusWatcher(monitor: monitor)
    }
}
