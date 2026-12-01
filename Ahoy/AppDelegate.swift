import AppKit
import AhoyCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = SessionMonitor(demo: UserDefaults.standard.bool(forKey: "AhoyDemo"))
    let updater = Updater()
    var notch: NotchController?
    private var focus: FocusWatcher?
    private var welcome: WelcomeWindow?
    private var tour: TourWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchController(monitor: monitor)
        focus = FocusWatcher(monitor: monitor)
        if UserDefaults.standard.bool(forKey: "AhoyTour") {
            tour = TourWindow()
            tour?.window?.orderFrontRegardless()
        }
        if UserDefaults.standard.bool(forKey: "AhoyWelcome") || WelcomeRules.shouldShow(status: HookSetup.status()) {
            welcome = WelcomeWindow()
            welcome?.present()
        }
    }
}
