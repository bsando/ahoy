import AppKit
import SwiftUI
import AhoyCore

/// Owns the borderless panel that draws the pill over the notch.
final class NotchController {
    private let monitor: SessionMonitor
    private let model = NotchModel()
    private let panel: NSPanel
    private var monitors: [Any] = []

    init(monitor: SessionMonitor) {
        self.monitor = monitor
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView: PillView(monitor: monitor, model: model) { [weak self] in self?.tapped() })
        // The pill can shrink under a resting cursor; re-check the hit area whenever its size changes.
        model.onResize = { [weak self] in self?.track() }

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.place() }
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
        place()
    }

    private var state: PillState { PillState.from(blocked: monitor.blocked, done: monitor.done, title: monitor.title) }

    private func place() {
        model.expanded = false
        panel.ignoresMouseEvents = true
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 }
        guard let screen,
              let geometry = NotchGeometry(screenFrame: screen.frame, safeAreaTop: screen.safeAreaInsets.top,
                                           auxiliaryLeft: screen.auxiliaryTopLeftArea,
                                           auxiliaryRight: screen.auxiliaryTopRightArea) else {
            model.geometry = nil
            panel.orderOut(nil)
            return
        }
        model.geometry = geometry
        let widest = geometry.expandedWidth(for: .blocked(title: "", detail: nil, others: 0))
        panel.setFrame(geometry.frame(size: CGSize(width: widest, height: PillView.maxHeight)), display: true)
        panel.orderFrontRegardless()
    }

    private func track() {
        guard let geometry = model.geometry else { return }
        let pill = geometry.frame(size: model.drawnSize).insetBy(dx: -2, dy: -2)
        let inside = pill.contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !inside
        // Even a quiet notch expands, so your sessions are always one hover away.
        if inside, !model.expanded, !monitor.isEmpty {
            model.expanded = true
        } else if !inside, model.expanded {
            model.expanded = false
            monitor.markAllDoneSeen()
        }
    }

    private func tapped() {
        switch state {
        case .blocked: if let record = monitor.blocked.first { Jumper.open(record, monitor: monitor) }
        case .done: if let record = monitor.done.last { Jumper.open(record, monitor: monitor) }
        case .quiet, .busy: break
        }
    }
}
