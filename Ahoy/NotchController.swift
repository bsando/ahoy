import AppKit
import AhoyCore

/// Keeps one `PillPanel` on each screen the "Show on" setting picks.
final class NotchController {
    private let monitor: SessionMonitor
    private var panels: [PillPanel] = []
    private var layout: Layout?
    private var monitors: [Any] = []
    private let settingsWatcher = SettingsWatcher()

    private struct Layout: Equatable {
        var frames: [CGRect]
        var notches: [Bool]
        var showOn: ScreenChoice
    }

    init(monitor: SessionMonitor) {
        self.monitor = monitor
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.rebuild(force: true) }
        settingsWatcher.onChange = { [weak self] in self?.rebuild(force: false) }
        // A global mouse-moved monitor needs no Accessibility permission; the local one covers Ahoy being active.
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in self?.track() }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.track()
            return event
        }) {
            monitors.append(local)
        }
        rebuild(force: true)
    }

    private static func geometry(for screen: NSScreen) -> NotchGeometry? {
        NotchGeometry(screenFrame: screen.frame, safeAreaTop: screen.safeAreaInsets.top,
                      auxiliaryLeft: screen.auxiliaryTopLeftArea, auxiliaryRight: screen.auxiliaryTopRightArea)
    }

    /// Display changes always rebuild, since a screen can move without the list changing.
    /// Defaults change for many reasons, so those only rebuild when "Show on" changed.
    private func rebuild(force: Bool) {
        let settings = AhoySettings()
        let screens = NSScreen.screens
        let notchGeometries = screens.map(Self.geometry(for:))
        let next = Layout(frames: screens.map(\.frame), notches: notchGeometries.map { $0 != nil }, showOn: settings.showOn)
        for panel in panels { panel.model.showDots = settings.quietDots }
        guard force || next != layout else { return }
        layout = next

        panels.forEach { $0.close() }
        let infos = screens.indices.map { ScreenInfo(id: $0, hasNotch: notchGeometries[$0] != nil) }
        panels = settings.showOn.screens(from: infos).map { info in
            let geometry = notchGeometries[info.id] ?? NotchGeometry(bubbleOn: screens[info.id].frame)
            return PillPanel(geometry: geometry, screenFrame: screens[info.id].frame, monitor: monitor, showDots: settings.quietDots) { [weak self] in self?.tapped() }
        }
    }

    private func track() {
        panels.forEach { $0.track() }
    }

    private func tapped() {
        switch PillState.from(blocked: monitor.flaggedBlocked, done: monitor.flaggedDone) {
        case .blocked: if let record = monitor.flaggedBlocked.first { Jumper.open(record, monitor: monitor) }
        case .done: if let record = monitor.flaggedDone.last { Jumper.open(record, monitor: monitor) }
        case .quiet, .busy: break
        }
    }
}

/// `UserDefaults.didChangeNotification` only covers changes made inside Ahoy; key-value observing
/// also sees `defaults write` from Terminal.
private final class SettingsWatcher: NSObject {
    var onChange: (() -> Void)?
    private let keys = [AhoySettings.showOnKey, AhoySettings.quietDotsKey]

    override init() {
        super.init()
        for key in keys { UserDefaults.standard.addObserver(self, forKeyPath: key, options: [], context: nil) }
    }

    deinit {
        for key in keys { UserDefaults.standard.removeObserver(self, forKeyPath: key) }
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?,
                               change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        DispatchQueue.main.async { [weak self] in self?.onChange?() }
    }
}
