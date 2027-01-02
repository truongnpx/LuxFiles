import AppKit

let canvas: CGFloat = 1024
let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset")
try? fm.removeItem(at: iconset)
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)

func tintedSymbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSImage? {
    let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)
    let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
    return base?.withSymbolConfiguration(cfg)
}

func drawIcon() {
    // macOS-style rounded square (824pt squircle area on a 1024 canvas)
    let inset: CGFloat = 92
    let box = NSRect(x: inset, y: inset, width: canvas - inset * 2, height: canvas - inset * 2)
    let radius: CGFloat = 188
    let shape = NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius)

    // Soft drop shadow under the tile
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
    shadow.shadowBlurRadius = 34
    shadow.shadowOffset = NSSize(width: 0, height: -16)
    shadow.set()
    NSColor(calibratedRed: 0.16, green: 0.30, blue: 0.82, alpha: 1).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Main gradient
    let grad = NSGradient(colors: [
        NSColor(calibratedRed: 0.24, green: 0.54, blue: 1.00, alpha: 1),
        NSColor(calibratedRed: 0.30, green: 0.33, blue: 0.94, alpha: 1),
        NSColor(calibratedRed: 0.44, green: 0.24, blue: 0.86, alpha: 1)
    ])!
    grad.draw(in: shape, angle: -68)

    // Glossy highlight at top
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    let gloss = NSGradient(colors: [NSColor.white.withAlphaComponent(0.30), NSColor.white.withAlphaComponent(0.0)])!
    gloss.draw(in: NSRect(x: box.minX, y: box.midY + 40, width: box.width, height: box.height / 2 - 40), angle: -90)
    // Inner border
    NSColor.white.withAlphaComponent(0.22).setStroke()
    let border = NSBezierPath(roundedRect: box.insetBy(dx: 4, dy: 4), xRadius: radius - 4, yRadius: radius - 4)
    border.lineWidth = 6
    border.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Drive glyph
    if let drive = tintedSymbol("internaldrive.fill", pointSize: 400, weight: .medium, color: .white) {
        let s = drive.size
        let rect = NSRect(x: (canvas - s.width) / 2, y: canvas / 2 - s.height / 2 + 66, width: s.width, height: s.height)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowColor = NSColor.black.withAlphaComponent(0.28)
        sh.shadowBlurRadius = 22
        sh.shadowOffset = NSSize(width: 0, height: -10)
        sh.set()
        drive.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()
    }

    // Folder badge bottom-right
    let badgeSize: CGFloat = 214
    let badgeRect = NSRect(x: box.maxX - badgeSize - 46, y: box.minY + 44, width: badgeSize, height: badgeSize)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.32)
    sh.shadowBlurRadius = 20
    sh.shadowOffset = NSSize(width: 0, height: -8)
    sh.set()
    let badge = NSBezierPath(roundedRect: badgeRect, xRadius: 62, yRadius: 62)
    NSGradient(colors: [
        NSColor(calibratedRed: 1.00, green: 0.72, blue: 0.20, alpha: 1),
        NSColor(calibratedRed: 1.00, green: 0.48, blue: 0.14, alpha: 1)
    ])!.draw(in: badge, angle: -70)
    NSGraphicsContext.restoreGraphicsState()

    // Hand-drawn folder glyph (crisp at every size)
    let cx = badgeRect.midX
    let cy = badgeRect.midY
    NSColor.white.withAlphaComponent(0.90).setFill()
    NSBezierPath(roundedRect: NSRect(x: cx - 60, y: cy + 16, width: 62, height: 34), xRadius: 12, yRadius: 12).fill()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: NSRect(x: cx - 60, y: cy - 48, width: 120, height: 88), xRadius: 16, yRadius: 16).fill()
}

func render(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(size) / canvas, y: CGFloat(size) / canvas)
    ctx.imageInterpolation = .high
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]
for (name, size) in entries {
    try! render(size: size).write(to: iconset.appendingPathComponent(name))
}
// Preview
try! render(size: 512).write(to: root.appendingPathComponent("Resources/AppIcon-preview.png"))
print("Rendered iconset")
