import AppKit
import SwiftUI

final class WelcomeWindow: NSWindowController, NSWindowDelegate {
    convenience init() {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        self.init(window: window)
        window.contentView = NSHostingView(rootView: WelcomeView { [weak window] in window?.close() })
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        window.center()
        window.delegate = self
    }

    /// The window outlives being closed, and its view would keep animating unseen; dropping the
    /// view cancels the tour.
    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
    }

    func present() {
        // Ahoy has no Dock icon, and macOS may decline to bring it forward at launch; without
        // orderFrontRegardless the window then stays off screen.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}

/// The README's GIF is recorded from this: the welcome tour alone, full size, so no real screen is shown.
/// Opened with `-AhoyTour YES`.
final class TourWindow: NSWindowController {
    convenience init() {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 700, height: 270), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: WelcomeAnimation(scale: 1, cornerRadius: 0))
        panel.center()
        self.init(window: panel)
    }
}
