// Draws Resources/AppIcon.icns and docs/icon.png: a Markdown heading mark with
// lines of text, in Iceberg colors.
// Usage: swift scripts/make-icon.swift
import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

let (orange, white, gray) = (color(0xE2A478), color(0xD2D4DE), color(0x6B7089))

// Coordinates are on a 1024-point canvas with the origin at the top left.
func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ width: CGFloat, _ color: NSColor) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: x1, y: 1024 - y1))
    path.line(to: NSPoint(x: x2, y: 1024 - y2))
    path.lineWidth = width
    path.lineCapStyle = .round
    color.setStroke()
    path.stroke()
}

func draw(points: Int) {
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: color(0x2E3550), ending: color(0x161821))!.draw(in: plate, angle: -90)
    if points > 32 {
        line(336, 262, 308, 446, 46, orange)
        line(446, 262, 418, 446, 46, orange)
        line(282, 318, 476, 318, 46, orange)
        line(270, 392, 464, 392, 46, orange)
        line(566, 358, 740, 358, 52, white)
        for (y, end) in [(552, 740), (648, 740), (744, 560)] as [(CGFloat, CGFloat)] { line(284, y, end, y, 44, gray) }
    } else {
        // Fewer, thicker strokes stay apart when small.
        line(348, 232, 314, 498, 62, orange)
        line(498, 232, 464, 498, 62, orange)
        line(262, 310, 562, 310, 62, orange)
        line(248, 420, 548, 420, 62, orange)
        line(676, 366, 776, 366, 68, white)
        line(270, 624, 754, 624, 66, color(0x818596))
        line(270, 762, 560, 762, 66, color(0x818596))
    }
}

func png(points: Int, scale: Int) throws -> Data {
    let side = points * scale
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
    draw(points: points)
    context.flushGraphics()
    return bitmap.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try png(points: points, scale: scale).write(to: set.appendingPathComponent(name))
    }
}
try png(points: 128, scale: 2).write(to: URL(fileURLWithPath: "docs/icon.png"))
let task = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"])
task.waitUntilExit()
exit(task.terminationStatus)
