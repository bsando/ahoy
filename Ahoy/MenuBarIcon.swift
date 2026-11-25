import AppKit

/// Menu bar images are template (monochrome) by default; the colored states
/// opt out with `isTemplate = false` and draw lazily so they follow light/dark menu bars.
enum MenuBarIcon {
    static let orange = NSColor(srgbRed: 1.0, green: 0x9F / 255.0, blue: 0x0A / 255.0, alpha: 1)
    static let green = NSColor(srgbRed: 0x30 / 255.0, green: 0xD1 / 255.0, blue: 0x58 / 255.0, alpha: 1)
    static let blue = NSColor(srgbRed: 0x40 / 255.0, green: 0xB0 / 255.0, blue: 0xFF / 255.0, alpha: 1)

    private static let pointSize: CGFloat = 14

    static func image(blocked: Int, done: Int) -> NSImage {
        if blocked > 0 { return blockedImage(count: blocked) }
        if done > 0 { return doneImage() }
        let plain = symbol("sailboat", color: nil)
        plain.isTemplate = true
        return plain
    }

    private static func blockedImage(count: Int) -> NSImage {
        let boat = symbol("sailboat.fill", color: orange)
        let text = NSAttributedString(string: "\(count)", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: orange,
        ])
        let size = NSSize(width: boat.size.width + 3 + text.size().width, height: max(boat.size.height, text.size().height))
        let image = NSImage(size: size, flipped: false) { _ in
            boat.draw(in: NSRect(x: 0, y: (size.height - boat.size.height) / 2, width: boat.size.width, height: boat.size.height))
            text.draw(at: NSPoint(x: boat.size.width + 3, y: (size.height - text.size().height) / 2))
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func doneImage() -> NSImage {
        let boat = symbol("sailboat", color: nil)
        let badge = symbol("checkmark.circle.fill", color: green, size: 8)
        let size = NSSize(width: boat.size.width + 3, height: boat.size.height)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.set()
            let tinted = boat.copy() as! NSImage
            tinted.lockFocus()
            NSColor.labelColor.set()
            NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop)
            tinted.unlockFocus()
            tinted.draw(in: NSRect(origin: .zero, size: boat.size))
            badge.draw(in: NSRect(x: size.width - badge.size.width, y: 0, width: badge.size.width, height: badge.size.height))
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func symbol(_ name: String, color: NSColor?, size: CGFloat = pointSize) -> NSImage {
        var configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
        if let color {
            configuration = configuration.applying(.init(paletteColors: [color]))
        }
        let base = NSImage(systemSymbolName: name, accessibilityDescription: "Ahoy") ?? NSImage()
        return base.withSymbolConfiguration(configuration) ?? base
    }
}
