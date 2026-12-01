import AppKit
import SwiftUI

final class WelcomeWindow: NSWindowController {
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
    }

    func present() {
        // Ahoy has no Dock icon, and macOS may decline to bring it forward at launch; without
        // orderFrontRegardless the window then stays off screen.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
