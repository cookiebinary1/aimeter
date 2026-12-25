// Regenerates Resources/AppIcon.icns: swift make-icon.swift
import AppKit

let set = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Drawn on a 1024 grid with Apple's 100 px margin around the tile.
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(px) / 1024)
    scale.concat()

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: color(0x0D1117), ending: color(0x263040))!.draw(in: tile, angle: 90)

    let center = NSPoint(x: 512, y: 480)
    func arc(from start: CGFloat, to end: CGFloat, _ stroke: NSColor) {
        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: 285, startAngle: start, endAngle: end, clockwise: true)
        path.lineWidth = 64
        path.lineCapStyle = .round
        stroke.setStroke()
        path.stroke()
    }
    arc(from: 220, to: -40, color(0x3A4554))
    arc(from: 220, to: 50, color(0x00C853))

    // The bolt from the website, 16x24 with y pointing down.
    let bolt = NSBezierPath()
    for (i, p) in [(9, 0), (1, 14), (7, 14), (5, 24), (16, 9), (9, 9)].enumerated() {
        let point = NSPoint(x: center.x + (CGFloat(p.0) - 8.5) * 14.5, y: center.y - (CGFloat(p.1) - 12) * 14.5)
        i == 0 ? bolt.move(to: point) : bolt.line(to: point)
    }
    bolt.close()
    color(0xF58BC8).setFill()
    bolt.fill()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try render(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try render(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
