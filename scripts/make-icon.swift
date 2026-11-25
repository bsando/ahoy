// Renders Ahoy's app icon set. Run from the repo root: swift scripts/make-icon.swift
import AppKit

let canvas: CGFloat = 1024
// macOS icons draw their own rounded square inside a margin (the Big Sur icon grid).
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let radius: CGFloat = 185

let orange = NSColor(srgbRed: 1.0, green: 0x9F / 255.0, blue: 0x0A / 255.0, alpha: 1)
let navyTop = NSColor(srgbRed: 0x16 / 255.0, green: 0x2E / 255.0, blue: 0x55 / 255.0, alpha: 1)
let navyBottom = NSColor(srgbRed: 0x07 / 255.0, green: 0x12 / 255.0, blue: 0x29 / 255.0, alpha: 1)

func render() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let shape = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)
    NSGradient(starting: navyTop, ending: navyBottom)!.draw(in: shape, angle: -90)

    let config = NSImage.SymbolConfiguration(pointSize: 470, weight: .regular)
        .applying(.init(paletteColors: [orange]))
    let boat = NSImage(systemSymbolName: "sailboat.fill", accessibilityDescription: nil)!
        .withSymbolConfiguration(config)!
    let size = boat.size
    boat.draw(in: CGRect(x: body.midX - size.width / 2, y: body.midY - size.height / 2 + 10,
                         width: size.width, height: size.height))

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func png(_ source: CGImage, pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    context.imageInterpolation = .high
    NSGraphicsContext.current = context
    context.cgContext.draw(source, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: "Ahoy/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let master = render().cgImage!

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon-\(points)@\(scale)x.png"
        try png(master, pixels: points * scale).write(to: out.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: out.appendingPathComponent("Contents.json"))
try Data(#"{"info":{"author":"xcode","version":1}}"#.utf8)
    .write(to: out.deletingLastPathComponent().appendingPathComponent("Contents.json"))
print("wrote \(images.count) images to \(out.path)")
