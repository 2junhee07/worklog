import AppKit

let W: CGFloat = 560, H: CGFloat = 380
let out = CommandLine.arguments[1]
let scale = CGFloat(Double(CommandLine.arguments[2]) ?? 1)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func rgb(_ h: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
func y(_ top: CGFloat) -> CGFloat { H - top }

let appX: CGFloat = 150, appsX: CGFloat = 410, iconY: CGFloat = 184
let slotTop: CGFloat = 116, slotH: CGFloat = 168, slotW: CGFloat = 164

rgb(0xf5f4fb).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
for (c, x, yy, r) in [(rgb(0x8fb8ff, 0.55), 30.0, 20.0, 300.0), (rgb(0xc7a6ff, 0.50), 540.0, 40.0, 280.0),
                      (rgb(0xffc4a3, 0.40), 520.0, 370.0, 260.0), (rgb(0x9fe6dc, 0.45), 40.0, 360.0, 260.0)] {
    NSGradient(colors: [c, c.withAlphaComponent(0)])!.draw(fromCenter: NSPoint(x: x, y: y(yy)), radius: 0,
                                                            toCenter: NSPoint(x: x, y: y(yy)), radius: r, options: [])
}

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, top: CGFloat) {
    let str = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    let sz = str.size()
    str.draw(at: NSPoint(x: (W - sz.width) / 2, y: y(top) - sz.height))
}

text("업무관리", size: 24, weight: .bold, color: rgb(0x1c1c2e), top: 34)
text("앱을 Applications 폴더로 끌어 놓으세요", size: 13, weight: .regular, color: rgb(0x55556e), top: 70)

for cx in [appX, appsX] {
    let card = NSBezierPath(roundedRect: NSRect(x: cx - slotW / 2, y: y(slotTop + slotH), width: slotW, height: slotH), xRadius: 34, yRadius: 34)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow(); sh.shadowColor = rgb(0x2a2050, 0.10); sh.shadowBlurRadius = 18; sh.shadowOffset = NSSize(width: 0, height: -4)
    sh.set(); rgb(0xffffff, 0.62).setFill(); card.fill()
    NSGraphicsContext.restoreGraphicsState()
    rgb(0xffffff, 0.95).setStroke(); card.lineWidth = 1; card.stroke()
}

let a0 = appX + slotW / 2 + 22, a1 = appsX - slotW / 2 - 22
let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: a0, y: y(iconY))); arrow.line(to: NSPoint(x: a1, y: y(iconY)))
arrow.move(to: NSPoint(x: a1 - 13, y: y(iconY) + 12)); arrow.line(to: NSPoint(x: a1, y: y(iconY))); arrow.line(to: NSPoint(x: a1 - 13, y: y(iconY) - 12))
arrow.lineWidth = 4.5; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
rgb(0x6a5cff, 0.85).setStroke(); arrow.stroke()

let strip = NSBezierPath(roundedRect: NSRect(x: 36, y: y(348), width: W - 72, height: 34), xRadius: 17, yRadius: 17)
rgb(0xffffff, 0.6).setFill(); strip.fill()
text("처음 열 때 막히면  시스템 설정 › 개인정보 보호 및 보안 › 그래도 열기", size: 11.5, weight: .medium, color: rgb(0x4a4a62), top: 323)

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print(out)
