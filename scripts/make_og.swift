// Makes web/assets/og.png (1200x630) for link previews. Run: swift scripts/make_og.swift
import AppKit

let size = NSSize(width: 1200, height: 630)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 630, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

NSColor(red: 0.035, green: 0.031, blue: 0.051, alpha: 1).setFill()
NSRect(origin: .zero, size: size).fill()

// soft violet glow behind the icon
let glow = NSGradient(colors: [NSColor(red: 0.46, green: 0.31, blue: 0.93, alpha: 0.45), .clear])!
glow.draw(fromCenter: NSPoint(x: 330, y: 315), radius: 0, toCenter: NSPoint(x: 330, y: 315), radius: 340, options: [])

let icon = NSImage(contentsOfFile: "Resources/icon-1024.png")!
icon.draw(in: NSRect(x: 130, y: 115, width: 400, height: 400))

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, at p: NSPoint, width: CGFloat, height: CGFloat) {
    let para = NSMutableParagraphStyle(); para.lineSpacing = 4
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: para]
    NSAttributedString(string: s, attributes: attrs).draw(in: NSRect(x: p.x, y: p.y, width: width, height: height))
}
text("EdgeSlide", size: 84, weight: .semibold, color: NSColor(white: 0.96, alpha: 1), at: NSPoint(x: 590, y: 370), width: 560, height: 110)
text("Your trackpad, with edges that do things.", size: 38, weight: .regular, color: NSColor(red: 0.65, green: 0.64, blue: 0.71, alpha: 1), at: NSPoint(x: 592, y: 245), width: 520, height: 110)
text("Free · Pro is $5 once", size: 26, weight: .medium, color: NSColor(red: 0.61, green: 0.48, blue: 1, alpha: 1), at: NSPoint(x: 592, y: 170), width: 520, height: 44)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "web/assets/og.png"))
print("wrote web/assets/og.png")
