import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let cg = NSGraphicsContext.current!.cgContext
func rgb(_ h: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)
NSGraphicsContext.saveGraphicsState()
let sh = NSShadow(); sh.shadowColor = rgb(0x1a1040, 0.35); sh.shadowBlurRadius = 24; sh.shadowOffset = NSSize(width: 0, height: -10)
sh.set(); rgb(0x5b6cff).setFill(); bodyPath.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
bodyPath.addClip()
NSGradient(colors: [rgb(0x3f86ff), rgb(0x6a5cff), rgb(0xb46cff)])!.draw(in: body, angle: -50)
for (c, x, y, r) in [(rgb(0x5fe0d4, 0.55), 170.0, 170.0, 420.0), (rgb(0xffb38a, 0.45), 900.0, 180.0, 380.0), (rgb(0x9fd8ff, 0.45), 180.0, 900.0, 360.0)] {
    NSGradient(colors: [c, c.withAlphaComponent(0)])!.draw(fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: r, options: [])
}

let panel = NSRect(x: 452, y: 196, width: 560, height: 632)
let panelPath = NSBezierPath(roundedRect: panel, xRadius: 72, yRadius: 72)
NSGraphicsContext.saveGraphicsState()
let ps = NSShadow(); ps.shadowColor = rgb(0x1a1040, 0.28); ps.shadowBlurRadius = 40; ps.shadowOffset = NSSize(width: -10, height: -14)
ps.set(); rgb(0xffffff, 0.82).setFill(); panelPath.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(colors: [rgb(0xffffff, 0.55), rgb(0xffffff, 0.0)])!.draw(in: panelPath, angle: -70)
rgb(0xffffff, 0.95).setStroke(); panelPath.lineWidth = 5; panelPath.stroke()

rgb(0x1c1c2e, 0.78).setFill()
NSBezierPath(roundedRect: NSRect(x: 512, y: 724, width: 190, height: 34), xRadius: 17, yRadius: 17).fill()
let rows: [(UInt32, CGFloat)] = [(0x0a84ff, 250), (0xff9f0a, 300), (0x30d158, 210)]
for (i, (color, len)) in rows.enumerated() {
    let y = 588 - CGFloat(i) * 136
    let box = NSRect(x: 512, y: y, width: 92, height: 92)
    rgb(color).setFill(); NSBezierPath(roundedRect: box, xRadius: 26, yRadius: 26).fill()
    let check = NSBezierPath()
    check.move(to: NSPoint(x: box.minX + 24, y: box.midY + 2))
    check.line(to: NSPoint(x: box.minX + 41, y: box.minY + 27))
    check.line(to: NSPoint(x: box.maxX - 22, y: box.maxY - 26))
    check.lineWidth = 13; check.lineCapStyle = .round; check.lineJoinStyle = .round
    NSColor.white.setStroke(); check.stroke()
    rgb(0x1c1c2e, 0.22).setFill()
    NSBezierPath(roundedRect: NSRect(x: 636, y: y + 30, width: len, height: 32), xRadius: 16, yRadius: 16).fill()
}
NSGraphicsContext.restoreGraphicsState()

rgb(0xffffff, 0.35).setStroke(); bodyPath.lineWidth = 3; bodyPath.stroke()

if CommandLine.arguments.contains("--installer") {
    let badge = NSBezierPath(ovalIn: NSRect(x: 600, y: 60, width: 330, height: 330))
    NSGraphicsContext.saveGraphicsState()
    let bs = NSShadow(); bs.shadowColor = rgb(0x1a1040, 0.35); bs.shadowBlurRadius = 30; bs.shadowOffset = NSSize(width: 0, height: -10)
    bs.set(); NSColor.white.setFill(); badge.fill()
    NSGraphicsContext.restoreGraphicsState()
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 765, y: 318)); arrow.line(to: NSPoint(x: 765, y: 140))
    arrow.move(to: NSPoint(x: 690, y: 212)); arrow.line(to: NSPoint(x: 765, y: 137)); arrow.line(to: NSPoint(x: 840, y: 212))
    arrow.lineWidth = 46; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    rgb(0x5a5cff).setStroke(); arrow.stroke()
}

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print(out)
