import AppKit

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let sizes: [(name: String, pixels: Int)] = [
    ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
    ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
    ("512x512", 512), ("512x512@2x", 1024),
]

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func clipped(to path: NSBezierPath, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func drawIcon(side: CGFloat) {
    let inset = side * 0.1
    let tile = NSRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
    let background = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
    NSGradient(starting: color(0xE8F6FC), ending: color(0x8FC6E4))!.draw(in: background, angle: -90)

    let bottle = TeaBottle.fitted(in: tile, heightFraction: 0.78)
    let body = TeaBottle.body(in: bottle)
    let shadow = NSShadow()
    shadow.shadowColor = color(0x1D4E6B, 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -side * 0.012)
    shadow.shadowBlurRadius = side * 0.03
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    color(0xFFFFFF, 0.55).setFill()
    body.fill()
    NSGraphicsContext.restoreGraphicsState()

    let liquid = TeaBottle.body(in: bottle.insetBy(dx: bottle.width * 0.06, dy: bottle.width * 0.06))
    clipped(to: NSBezierPath(rect: TeaBottle.liquidClip(in: bottle))) {
        NSGradient(starting: color(0xEA823A), ending: color(0x9E3410))!.draw(in: liquid, angle: -90)
    }

    clipped(to: body) {
        let ice = color(0xFFFFFF, 0.42)
        ice.setFill()
        let cube = bottle.width * 0.22
        let levelY = bottle.minY + bottle.height * TeaBottle.liquidLevel
        for (dx, dy, angle) in [(-0.2, 0.2, 12.0), (0.18, 0.4, -18.0)] {
            let transform = NSAffineTransform()
            transform.translateX(by: bottle.midX + bottle.width * dx, yBy: levelY - cube * dy)
            transform.rotate(byDegrees: angle)
            let path = NSBezierPath(roundedRect: NSRect(x: -cube / 2, y: -cube / 2, width: cube, height: cube),
                                    xRadius: cube * 0.22, yRadius: cube * 0.22)
            path.transform(using: transform as AffineTransform)
            path.fill()
        }

        let label = NSRect(x: bottle.minX, y: bottle.minY + bottle.height * 0.29,
                           width: bottle.width, height: bottle.height * 0.19)
        color(0xFFF6E6).setFill()
        label.fill()
        color(0xC23A1A).setFill()
        NSRect(x: label.minX, y: label.maxY - label.height * 0.14, width: label.width, height: label.height * 0.14).fill()
        NSRect(x: label.minX, y: label.minY, width: label.width, height: label.height * 0.14).fill()
        let leaf = NSBezierPath()
        let center = NSPoint(x: label.midX, y: label.midY)
        let leafWidth = label.width * 0.34
        leaf.move(to: NSPoint(x: center.x - leafWidth / 2, y: center.y))
        leaf.curve(to: NSPoint(x: center.x + leafWidth / 2, y: center.y),
                   controlPoint1: NSPoint(x: center.x - leafWidth / 4, y: center.y + label.height * 0.42),
                   controlPoint2: NSPoint(x: center.x + leafWidth / 4, y: center.y + label.height * 0.3))
        leaf.curve(to: NSPoint(x: center.x - leafWidth / 2, y: center.y),
                   controlPoint1: NSPoint(x: center.x + leafWidth / 4, y: center.y - label.height * 0.3),
                   controlPoint2: NSPoint(x: center.x - leafWidth / 4, y: center.y - label.height * 0.42))
        color(0x4E8A2E).setFill()
        leaf.fill()

        color(0xFFFFFF, 0.5).setFill()
        NSBezierPath(roundedRect: NSRect(x: bottle.minX + bottle.width * 0.14, y: bottle.minY + bottle.height * 0.52,
                                         width: bottle.width * 0.08, height: bottle.height * 0.2),
                     xRadius: bottle.width * 0.045, yRadius: bottle.width * 0.045).fill()
    }

    color(0x6E8A99, 0.55).setStroke()
    body.lineWidth = max(1, side * 0.006)
    body.stroke()

    let cap = TeaBottle.cap(in: bottle)
    NSGradient(starting: color(0xD8452A), ending: color(0x9E2A14))!.draw(in: cap, angle: -90)
}

func render(pixels: Int, draw: (CGFloat) -> Void) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    draw(CGFloat(pixels))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
for size in sizes {
    try render(pixels: size.pixels, draw: drawIcon).write(to: outputDirectory.appendingPathComponent("icon_\(size.name).png"))
}
