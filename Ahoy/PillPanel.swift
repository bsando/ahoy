import AppKit
import SwiftUI
import AhoyCore

/// One screen's borderless panel: the pill under a notch, or the bubble on a screen without one.
final class PillPanel {
    let model = NotchModel()
    private let panel: NSPanel
    private let monitor: SessionMonitor
    private let screenFrame: CGRect
    private var observers: [NSObjectProtocol] = []

    init(geometry: NotchGeometry, screenFrame: CGRect, monitor: SessionMonitor, showDots: Bool, onTap: @escaping () -> Void) {
        self.monitor = monitor
        self.screenFrame = screenFrame
        model.geometry = geometry
        model.showDots = showDots
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView: PillView(monitor: monitor, model: model, onTap: onTap))
        // The pill can shrink under a resting cursor; re-check the hit area whenever its size changes.
        model.onResize = { [weak self] in self?.track() }

        let widest = geometry.expandedWidth(for: .blocked(title: "", detail: nil, others: 0))
        panel.setFrame(geometry.frame(size: CGSize(width: widest, height: PillView.maxHeight)), display: true)
        panel.orderFrontRegardless()

        // A notch screen keeps its black strip in full screen, so only the bubble needs to get out of the way.
        if geometry.kind == .bubble {
            let center = NSWorkspace.shared.notificationCenter
            for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    self?.checkFullScreen()
                })
            }
            checkFullScreen()
        }
    }

    private func checkFullScreen() {
        model.fullScreen = FullScreen.covers(screenFrame, windows: Self.visibleWindowFrames())
    }

    /// Window bounds need no Screen Recording permission. They come in top-left coordinates
    /// from the primary display, so they're flipped to match `NSScreen` frames.
    private static func visibleWindowFrames() -> [CGRect] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]],
              let primaryHeight = NSScreen.screens.first?.frame.height else { return [] }
        return list.compactMap { info in
            guard info[kCGWindowLayer as String] as? Int == 0,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
        }
    }

    private var quiet: Bool {
        switch PillState.from(blocked: monitor.flaggedBlocked, done: monitor.flaggedDone) {
        case .quiet, .busy: true
        case .done, .blocked: false
        }
    }

    func track() {
        guard let geometry = model.geometry else { return }
        let pill = geometry.frame(size: model.drawnSize).insetBy(dx: -2, dy: -2)
        let hidden = model.fullScreen && quiet && !model.expanded
        // With no sessions there's nothing to open, so the quiet pill must not swallow menu bar clicks.
        let inside = !hidden && !monitor.isEmpty && pill.contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !inside
        // Even a quiet pill expands, so your sessions are always one hover away.
        if inside, !model.expanded {
            model.expanded = true
        } else if !inside, model.expanded {
            model.expanded = false
            if AhoySettings().hoverMarksSeen { monitor.markAllDoneSeen() }
        }
    }

    func close() {
        // A display unplugged under the cursor never sends the mouse-out that marks done sessions seen.
        if model.expanded {
            model.expanded = false
            if AhoySettings().hoverMarksSeen { monitor.markAllDoneSeen() }
        }
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        model.onResize = nil
        panel.orderOut(nil)
        panel.close()
    }
}
