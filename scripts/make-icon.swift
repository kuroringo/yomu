// Draws Resources/AppIcon.icns: 読 on the Iceberg background, set in BIZ UDMincho
// (SIL Open Font License), which macOS offers as a download in Font Book.
// Usage: swift scripts/make-icon.swift
import AppKit

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

for (points, scale) in [16, 32, 128, 256, 512].flatMap({ [($0, 1), ($0, 2)] }) {
    let side = CGFloat(points * scale)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(side), pixelsHigh: Int(side), bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let plate = NSRect(x: 0, y: 0, width: side, height: side).insetBy(dx: side * 0.1, dy: side * 0.1)
    let shape = NSBezierPath(roundedRect: plate, xRadius: plate.width * 0.225, yRadius: plate.width * 0.225)
    NSGradient(starting: color(0x2A3047), ending: color(0x161821))!.draw(in: shape, angle: -90)
    let font = NSFontManager.shared.font(withFamily: "BIZ UDMincho", traits: [], weight: 5, size: side * 0.5)!
    let text = NSAttributedString(string: "読", attributes: [.font: font, .foregroundColor: color(0xC6C8D1), .strokeColor: color(0xC6C8D1), .strokeWidth: -3])
    let context = NSGraphicsContext.current!.cgContext
    let line = CTLineCreateWithAttributedString(text)
    let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.textPosition = CGPoint(x: plate.midX - ink.midX, y: plate.midY - ink.midY)
    CTLineDraw(line, context)
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
}
try? FileManager.default.createDirectory(atPath: "docs", withIntermediateDirectories: true)
try Data(contentsOf: set.appendingPathComponent("icon_128x128@2x.png")).write(to: URL(fileURLWithPath: "docs/icon.png"))
let task = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"])
task.waitUntilExit()
exit(task.terminationStatus)
