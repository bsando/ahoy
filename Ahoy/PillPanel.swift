import AppKit
import SwiftUI
import AhoyCore

/// One screen's borderless panel: the pill under a notch, or the bubble on a screen without one.
final class PillPanel {
    let model = NotchModel()
    private let panel: NSPanel
    private let monitor: SessionMonitor

    init(geometry: NotchGeometry, monitor: SessionMonitor, showDots: Bool, onTap: @escaping () -> Void) {
        self.monitor = monitor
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
    }

    func track() {
        guard let geometry = model.geometry else { return }
        let pill = geometry.frame(size: model.drawnSize).insetBy(dx: -2, dy: -2)
        let inside = pill.contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !inside
        // Even a quiet pill expands, so your sessions are always one hover away.
        if inside, !model.expanded, !monitor.isEmpty {
            model.expanded = true
        } else if !inside, model.expanded {
            model.expanded = false
            monitor.markAllDoneSeen()
        }
    }

    func close() {
        model.onResize = nil
        panel.orderOut(nil)
        panel.close()
    }
}
