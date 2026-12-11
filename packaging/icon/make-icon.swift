// Draws the WindSurf icon (1024x1024 PNG): Wine-style burgundy,
// with a windsurf sail on a wave.
import AppKit

// Usage: swift make-icon.swift out.png [red|blue|green]
//   red   = 64-bit only build, blue = 32+64-bit (WoW64) build,
//   green = 32+64-bit build with FSR upscaling on by default
let colour = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "red"
let palette = colour == "blue"
    ? (top: NSColor(calibratedRed: 0.20, green: 0.55, blue: 0.98, alpha: 1),
       bottom: NSColor(calibratedRed: 0.04, green: 0.18, blue: 0.52, alpha: 1),
       band: NSColor(calibratedRed: 0.06, green: 0.30, blue: 0.72, alpha: 1))
    : colour == "green"
    ? (top: NSColor(calibratedRed: 0.22, green: 0.82, blue: 0.38, alpha: 1),
       bottom: NSColor(calibratedRed: 0.03, green: 0.38, blue: 0.14, alpha: 1),
       band: NSColor(calibratedRed: 0.06, green: 0.56, blue: 0.22, alpha: 1))
    : (top: NSColor(calibratedRed: 0.85, green: 0.16, blue: 0.24, alpha: 1),
       bottom: NSColor(calibratedRed: 0.42, green: 0.03, blue: 0.12, alpha: 1),
       band: NSColor(calibratedRed: 0.62, green: 0.06, blue: 0.16, alpha: 1))

let S: CGFloat = 1024
let img = NSImage(size: NSSize(width: S, height: S))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// background: macOS-style rounded square, burgundy gradient
let inset: CGFloat = 100
let rect = CGRect(x: inset, y: inset, width: S - 2*inset, height: S - 2*inset)
let bg = CGPath(roundedRect: rect, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(bg); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(bg); ctx.clip()
let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
    palette.top.cgColor, palette.bottom.cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: S/2, y: S - inset), end: CGPoint(x: S/2, y: inset), options: [])

// waves
func wave(_ y: CGFloat, _ amp: CGFloat, _ color: NSColor) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: 0))
    p.addLine(to: CGPoint(x: 0, y: y))
    var x: CGFloat = 0
    while x < S {
        p.addCurve(to: CGPoint(x: x + 220, y: y),
                   control1: CGPoint(x: x + 70, y: y + amp), control2: CGPoint(x: x + 150, y: y + amp))
        x += 220
        p.addCurve(to: CGPoint(x: x + 220, y: y),
                   control1: CGPoint(x: x + 70, y: y - amp*0.6), control2: CGPoint(x: x + 150, y: y - amp*0.6))
        x += 220
    }
    p.addLine(to: CGPoint(x: S, y: 0)); p.closeSubpath()
    ctx.addPath(p); ctx.setFillColor(color.cgColor); ctx.fillPath()
}
wave(330, 48, NSColor.white.withAlphaComponent(0.18))
wave(270, 40, NSColor.white.withAlphaComponent(0.30))

// board
let board = CGMutablePath()
board.move(to: CGPoint(x: 300, y: 318))
board.addCurve(to: CGPoint(x: 760, y: 330), control1: CGPoint(x: 450, y: 290), control2: CGPoint(x: 680, y: 296))
board.addCurve(to: CGPoint(x: 300, y: 348), control1: CGPoint(x: 700, y: 356), control2: CGPoint(x: 420, y: 362))
board.closeSubpath()
ctx.addPath(board); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()

// mast
ctx.setStrokeColor(NSColor.white.cgColor); ctx.setLineWidth(16); ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: 520, y: 345)); ctx.addLine(to: CGPoint(x: 470, y: 800)); ctx.strokePath()

// sail (white, curved, with a burgundy stripe)
let sail = CGMutablePath()
sail.move(to: CGPoint(x: 470, y: 800))
sail.addCurve(to: CGPoint(x: 735, y: 400), control1: CGPoint(x: 640, y: 760), control2: CGPoint(x: 760, y: 560))
sail.addLine(to: CGPoint(x: 516, y: 372))
sail.closeSubpath()
ctx.addPath(sail); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()
let band = CGMutablePath()
band.move(to: CGPoint(x: 494, y: 590))
band.addCurve(to: CGPoint(x: 740, y: 530), control1: CGPoint(x: 600, y: 600), control2: CGPoint(x: 700, y: 570))
band.addLine(to: CGPoint(x: 744, y: 470))
band.addCurve(to: CGPoint(x: 501, y: 520), control1: CGPoint(x: 690, y: 505), control2: CGPoint(x: 590, y: 525))
band.closeSubpath()
ctx.addPath(sail); ctx.clip()
ctx.addPath(band); ctx.setFillColor(palette.band.cgColor); ctx.fillPath()
ctx.restoreGState()
img.unlockFocus()

let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
