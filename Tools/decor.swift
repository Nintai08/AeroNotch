import AppKit
// Le fond des captures de la documentation.
//   decor zone <haut|droite|bas|coin> <largeur> <hauteur>  → écrit « x,y,largeur,hauteur » pour screencapture
//   decor pose <x,y,largeur,hauteur>                   → pose le fond à cet endroit, 30 secondes au plus
//   decor logo <app> <fichier.png>                     → le logo tel que macOS le montre
let args = CommandLine.arguments, app = NSApplication.shared
app.setActivationPolicy(.accessory)
let screen = (NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main!).frame

func png(_ size: Int, _ draw: (NSRect) -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.current?.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

final class Backdrop: NSView {
    override func draw(_ dirty: NSRect) {
        // Peint à l'échelle de l'écran : chaque capture en montre un morceau différent.
        NSGradient(colors: [NSColor(srgbRed: 0.16, green: 0.28, blue: 0.62, alpha: 1), NSColor(srgbRed: 0.47, green: 0.32, blue: 0.68, alpha: 1), NSColor(srgbRed: 0.93, green: 0.51, blue: 0.52, alpha: 1), NSColor(srgbRed: 0.98, green: 0.74, blue: 0.48, alpha: 1)])!.draw(in: bounds, angle: -62)
        for (x, y, r, color) in [(0.16, 0.30, 0.42, NSColor(srgbRed: 0.35, green: 0.66, blue: 0.95, alpha: 0.75)), (0.80, 0.82, 0.38, NSColor(srgbRed: 0.98, green: 0.45, blue: 0.62, alpha: 0.65)), (0.55, 0.10, 0.36, NSColor(srgbRed: 1, green: 0.86, blue: 0.56, alpha: 0.75))] {
            let c = NSPoint(x: bounds.width * x, y: bounds.height * y)
            NSGradient(starting: color, ending: color.withAlphaComponent(0))!.draw(fromCenter: c, radius: 0, toCenter: c, radius: bounds.width * r, options: [])
        }
    }
}

switch args.count > 1 ? args[1] : "" {
case "zone":
    let w = Double(args[3])!, h = Double(args[4])!
    switch args[2] {
    case "droite": print("\(Int(screen.width - w)),\(Int(screen.height / 2 - h / 2)),\(Int(w)),\(Int(h))")
    case "bas": print("\(Int(screen.width / 2 - w / 2)),\(Int(screen.height - h)),\(Int(w)),\(Int(h))")
    case "coin": print("0,0,\(Int(w)),\(Int(h))")
    default: print("\(Int(screen.width / 2 - w / 2)),0,\(Int(w)),\(Int(h))")
    }
case "pose":
    let q = args[2].split(separator: ",").map { CGFloat(Double($0)!) }, r = NSRect(x: screen.minX + q[0], y: screen.maxY - q[1] - q[3], width: q[2], height: q[3])
    let panel = NSPanel(contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.level = NSWindow.Level(rawValue: 29); panel.ignoresMouseEvents = true
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    panel.contentView = Backdrop(); panel.setFrame(r, display: true); panel.orderFrontRegardless()
    DispatchQueue.main.asyncAfter(deadline: .now() + 30) { exit(0) }
    app.run()
case "logo":
    let icon = NSWorkspace.shared.icon(forFile: args[2])
    try! png(256) { icon.draw(in: $0) }.write(to: URL(fileURLWithPath: args[3]))
default: print("decor zone|pose|logo")
}
