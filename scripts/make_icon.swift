// Renders the EdgeSlide app icon: swift tools/make_icon.swift <out-dir>
import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let u = CGFloat(px) / 1024
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: u, y: u)

    // Tile (macOS icon grid: 824pt body inside 1024 canvas)
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 184, yRadius: 184)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill(); tilePath.fill()
    ctx.restoreGState()
    tilePath.addClip()
    NSGradient(colors: [NSColor(srgbRed: 0.43, green: 0.30, blue: 0.95, alpha: 1),
                        NSColor(srgbRed: 0.05, green: 0.74, blue: 0.95, alpha: 1)])!
        .draw(in: tile, angle: -50)
    // soft top highlight
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.28), NSColor.white.withAlphaComponent(0)])!
        .draw(in: NSRect(x: 100, y: 520, width: 824, height: 404), angle: -90)

    // Trackpad body
    let pad = NSRect(x: 232, y: 330, width: 560, height: 364)
    let padPath = NSBezierPath(roundedRect: pad, xRadius: 74, yRadius: 74)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 30, color: NSColor.black.withAlphaComponent(0.3).cgColor)
    NSColor.white.withAlphaComponent(0.96).setFill(); padPath.fill()
    ctx.restoreGState()

    // Right edge strip (the slider)
    let strip = NSRect(x: pad.maxX - 112, y: pad.minY + 28, width: 84, height: pad.height - 56)
    let stripPath = NSBezierPath(roundedRect: strip, xRadius: 42, yRadius: 42)
    NSGradient(colors: [NSColor(srgbRed: 0.43, green: 0.30, blue: 0.95, alpha: 1),
                        NSColor(srgbRed: 0.05, green: 0.74, blue: 0.95, alpha: 1)])!
        .draw(in: stripPath, angle: -90)

    // Fill level + thumb
    let thumb = NSRect(x: strip.minX - 10, y: strip.midY + 14, width: 104, height: 104)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 16, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.white.setFill(); NSBezierPath(ovalIn: thumb).fill()
    ctx.restoreGState()
    NSColor(srgbRed: 0.43, green: 0.30, blue: 0.95, alpha: 1).setFill()
    NSBezierPath(ovalIn: thumb.insetBy(dx: 34, dy: 34)).fill()

    // Faint level ticks on the pad
    NSColor(srgbRed: 0.43, green: 0.30, blue: 0.95, alpha: 0.22).setFill()
    for i in 0..<5 {
        let w: CGFloat = i == 2 ? 140 : 96
        NSBezierPath(roundedRect: NSRect(x: pad.minX + 64, y: pad.minY + 70 + CGFloat(i) * 52, width: w, height: 18),
                     xRadius: 9, yRadius: 9).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let set = out.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
                   ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    try! render(px).write(to: set.appendingPathComponent("icon_\(name).png"))
}
try! render(1024).write(to: out.appendingPathComponent("icon-1024.png"))
