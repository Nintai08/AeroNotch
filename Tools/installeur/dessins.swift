import AppKit
// Les dessins de l'installeur et de la page d'accueil, faits par du code comme le logo.
//   dessins fond <dossier>        → fond.png et fond@2x.png, le fond de la fenêtre du DMG
//   dessins bouton <fichier.png>  → le bouton « Télécharger » du README
let args = CommandLine.arguments

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func png(_ size: NSSize, scale: CGFloat, to path: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.current?.flushGraphics()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

func glow(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ tint: NSColor) {
    let c = NSPoint(x: x, y: y)
    soft(tint, tint.alphaComponent).draw(fromCenter: c, radius: 0, toCenter: c, radius: radius, options: [])
}

/// Un fondu sans bord visible : la baisse ralentit aux deux bouts.
func soft(_ tint: NSColor, _ alpha: CGFloat) -> NSGradient {
    let steps = (0...12).map { CGFloat($0) / 12 }
    return NSGradient(colors: steps.map { tint.withAlphaComponent(alpha * (1 - $0 * $0 * (3 - 2 * $0))) }, atLocations: steps, colorSpace: .sRGB)!
}

func text(_ string: String, size: CGFloat, weight: NSFont.Weight, alpha: CGFloat = 1, center: NSPoint) {
    let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor(white: 1, alpha: alpha)])
    let s = line.size()
    line.draw(at: NSPoint(x: center.x - s.width / 2, y: center.y - s.height / 2))
}

/// La fenêtre fait 660 × 420. Le Finder écrit les noms en noir ou en blanc selon le mode clair ou sombre :
/// derrière eux, le fond reste d'une clarté moyenne, où les deux se lisent.
func background() {
    let w: CGFloat = 660, h: CGFloat = 460
    let area = NSRect(x: 0, y: 0, width: w, height: h)
    NSGradient(colors: [color(0x4774CC), color(0x7D68C6), color(0xB95D9C)])!.draw(in: area, angle: 0)
    glow(180, h - 175, 190, color(0x8FC4FF, 0.42))
    glow(480, h - 175, 190, color(0xFFB4C4, 0.42))
    // Le noir qui part de l'encoche, comme dans l'app.
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.translateBy(x: w / 2, y: h); context.scaleBy(x: 2.3, y: 1)
    soft(color(0x05060C), 0.96).draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: 140, options: [])
    context.restoreGState()
    let notch = NSBezierPath(roundedRect: NSRect(x: w / 2 - 92, y: h - 32, width: 184, height: 60), xRadius: 11, yRadius: 11)
    color(0x000000).setFill(); notch.fill()
    text("Aero Notch", size: 19, weight: .semibold, center: NSPoint(x: w / 2, y: h - 56))
    // Trois chevrons, du plus discret au plus net : le sens du geste.
    for i in 0..<3 {
        let x = w / 2 - 22 + CGFloat(i) * 17, y = h - 190, chevron = NSBezierPath()
        chevron.move(to: NSPoint(x: x, y: y + 13)); chevron.line(to: NSPoint(x: x + 11, y: y)); chevron.line(to: NSPoint(x: x, y: y - 13))
        chevron.lineWidth = 5; chevron.lineCapStyle = .round; chevron.lineJoinStyle = .round
        NSColor(white: 1, alpha: 0.35 + 0.3 * CGFloat(i)).setStroke(); chevron.stroke()
    }
    // Le bas, assombri en douceur pour lire les consignes.
    soft(color(0x0A0C1C), 0.66).draw(in: NSRect(x: 0, y: 0, width: w, height: 185), angle: 90)
    text("Glisser l'app dans Applications", size: 16, weight: .semibold, center: NSPoint(x: w / 2, y: h - 338))
    text("Premier lancement bloqué ? Réglages Système › Confidentialité et sécurité › Ouvrir quand même", size: 11.5, weight: .medium, alpha: 0.88, center: NSPoint(x: w / 2, y: h - 362))
}

func button() {
    let area = NSRect(x: 0, y: 0, width: 360, height: 76), shape = NSBezierPath(roundedRect: area.insetBy(dx: 1, dy: 1), xRadius: 37, yRadius: 37)
    shape.addClip()
    NSGradient(colors: [color(0x2C66D9), color(0x6B4FC4), color(0xB8437A)])!.draw(in: area, angle: 0)
    glow(90, 0, 130, color(0x7CC0FF, 0.35)); glow(300, 0, 120, color(0xFFA08C, 0.3))
    NSGradient(starting: NSColor(white: 1, alpha: 0.22), ending: NSColor(white: 1, alpha: 0))!.draw(in: NSRect(x: 0, y: 38, width: 360, height: 38), angle: -90)
    NSColor(white: 1, alpha: 0.3).setStroke(); shape.lineWidth = 2; shape.stroke()
    let arrow = NSBezierPath(); arrow.lineWidth = 4; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 48, y: 55)); arrow.line(to: NSPoint(x: 48, y: 33))
    arrow.move(to: NSPoint(x: 39, y: 41)); arrow.line(to: NSPoint(x: 48, y: 32)); arrow.line(to: NSPoint(x: 57, y: 41))
    arrow.move(to: NSPoint(x: 36, y: 22)); arrow.line(to: NSPoint(x: 60, y: 22))
    NSColor.white.setStroke(); arrow.stroke()
    text("Télécharger pour Mac", size: 21, weight: .semibold, center: NSPoint(x: 198, y: 47))
    text("Gratuit · macOS 26 · puce Apple", size: 13, weight: .medium, alpha: 0.92, center: NSPoint(x: 198, y: 23))
}

switch args.count > 2 ? args[1] : "" {
case "fond":
    png(NSSize(width: 660, height: 460), scale: 1, to: args[2] + "/fond.png", background)
    png(NSSize(width: 660, height: 460), scale: 2, to: args[2] + "/fond@2x.png", background)
case "bouton": png(NSSize(width: 360, height: 76), scale: 2, to: args[2], button)
default: print("dessins fond <dossier> | bouton <fichier.png>")
}
