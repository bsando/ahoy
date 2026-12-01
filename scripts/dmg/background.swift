// Draws the DMG window background. Regenerate with:
//   swift scripts/dmg/background.swift /tmp && tiffutil -cathidpicheck /tmp/background.png /tmp/background@2x.png -out scripts/dmg/background.tiff
import AppKit

let size = CGSize(width: 660, height: 400)
let paperTop = NSColor(srgbRed: 0xF8/255, green: 0xF9/255, blue: 0xFB/255, alpha: 1)
let paperBottom = NSColor(srgbRed: 0xE9/255, green: 0xEE/255, blue: 0xF4/255, alpha: 1)
let navy = NSColor(srgbRed: 0x08/255, green: 0x21/255, blue: 0x41/255, alpha: 1)
let orange = NSColor(srgbRed: 1, green: 0xAE/255, blue: 0x01/255, alpha: 1)

func render(scale: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    // Finder's coordinates start top-left; flip so the numbers below match create-dmg's.
    // Finder keeps its toolbar on macOS 26, which hides roughly the bottom 70 pt, so nothing sits below y 320.
    ctx.cgContext.translateBy(x: 0, y: size.height)
    ctx.cgContext.scaleBy(x: 1, y: -1)

    NSGradient(starting: paperBottom, ending: paperTop)!.draw(in: CGRect(origin: .zero, size: size), angle: 90)

    for (i, y) in [296.0, 314.0].enumerated() {
        let wave = NSBezierPath()
        wave.move(to: CGPoint(x: 0, y: y))
        stride(from: 0.0, through: size.width, by: 4).forEach { x in
            wave.line(to: CGPoint(x: x, y: y + 6 * sin((x + Double(i) * 40) / 38)))
        }
        wave.lineWidth = 2.5
        navy.withAlphaComponent(i == 0 ? 0.10 : 0.06).setStroke()
        wave.stroke()
    }

    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 262, y: 160))
    arrow.line(to: CGPoint(x: 392, y: 160))
    arrow.move(to: CGPoint(x: 376, y: 146))
    arrow.line(to: CGPoint(x: 394, y: 160))
    arrow.line(to: CGPoint(x: 376, y: 174))
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    orange.withAlphaComponent(0.9).setStroke()
    arrow.stroke()


    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let out = CommandLine.arguments[1]
for (scale, name) in [(1.0, "background.png"), (2.0, "background@2x.png")] {
    try! render(scale: scale).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name)"))
}
