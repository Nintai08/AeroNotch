import AppKit
// L'icône : une nuit bleue, l'encoche dont le noir coule dans un panneau de verre, et les barres du son.
let side: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let c = NSGraphicsContext.current!.cgContext
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(red: r, green: g, blue: b, alpha: a) }
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
NSBezierPath(roundedRect: tile, xRadius: 186, yRadius: 186).addClip()
NSGradient(colors: [color(0.02, 0.13, 0.20), color(0.05, 0.38, 0.45), color(0.55, 0.85, 0.75)])!.draw(in: tile, angle: -90)
NSGradient(colors: [color(0.93, 1, 0.92), color(0.70, 0.95, 0.84)])!.draw(in: NSBezierPath(ovalIn: NSRect(x: 270, y: 150, width: 484, height: 484)), angle: -70)
let panel = NSBezierPath(roundedRect: NSRect(x: 196, y: 400, width: 632, height: 700), xRadius: 130, yRadius: 130)
c.saveGState(); panel.addClip()
NSGradient(colorsAndLocations: (color(0, 0, 0, 0.97), 0), (color(0, 0, 0, 0.92), 0.45), (color(0.25, 0.13, 0.04, 0.80), 0.78), (color(0.45, 0.24, 0.08, 0.45), 1))!.draw(in: NSRect(x: 196, y: 400, width: 632, height: 524), angle: -90)
c.restoreGState()
color(1, 1, 1, 0.55).setStroke(); panel.lineWidth = 7; panel.stroke()
NSColor.black.setFill(); NSBezierPath(roundedRect: NSRect(x: 352, y: 800, width: 320, height: 220), xRadius: 44, yRadius: 44).fill()
for (i, h) in [90.0, 170, 230, 140, 100].enumerated() {
    color(1, 0.76, 0.42).setFill()
    NSBezierPath(roundedRect: NSRect(x: 352 + Double(i) * 70, y: 610 - h / 2, width: 40, height: h), xRadius: 20, yRadius: 20).fill()
}
NSGraphicsContext.current!.flushGraphics()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
