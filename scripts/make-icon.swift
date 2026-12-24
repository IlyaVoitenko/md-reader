// Draws the app icon and writes every size the asset catalog needs.
// Usage: swift scripts/make-icon.swift MDReader/Assets.xcassets/AppIcon.appiconset
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")

func drawIcon(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let scale = CGFloat(pixels) / 1024
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824).applying(.init(scaleX: scale, y: scale))
    let shape = NSBezierPath(roundedRect: tile, xRadius: 186 * scale, yRadius: 186 * scale)

    NSGradient(
        starting: NSColor(srgbRed: 0.33, green: 0.68, blue: 1.0, alpha: 1),
        ending: NSColor(srgbRed: 0.02, green: 0.36, blue: 0.90, alpha: 1)
    )!.draw(in: shape, angle: -90)

    let base = NSFont.systemFont(ofSize: 400 * scale, weight: .bold)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: base.pointSize) } ?? base
    let text = NSAttributedString(
        string: "M↓",
        attributes: [.font: font, .foregroundColor: NSColor.white, .kern: -8 * scale]
    )
    let size = text.size()
    text.draw(at: NSPoint(x: tile.midX - size.width / 2, y: tile.midY - size.height / 2))

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = "icon_\(points)x\(points)\(factor == 2 ? "@2x" : "").png"
        try drawIcon(pixels: points * factor).write(to: output.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(factor)x", "filename": name])
    }
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("Contents.json"))
