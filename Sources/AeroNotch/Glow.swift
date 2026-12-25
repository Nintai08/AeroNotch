import AppKit
import NotchCore

/// Micro coupé : une lueur rouge, très fine et douce, tout en bas de l'écran. Elle reste tant que le micro l'est.
/// Dessinée par la carte graphique, elle ne coûte rien une fois posée.
@MainActor
final class Glow {
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "lueurMicro") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "lueurMicro") }
    }
    /// La lumière occupe la moitié du bas ; le reste lui laisse la place de monter un instant.
    private static let height: CGFloat = 100
    private var panels: [NSPanel] = [], shown = false, leaving: DispatchWorkItem?

    func set(_ on: Bool) {
        guard on != shown else { return }
        shown = on
        leaving?.cancel(); leaving = nil
        if on {
            panels.forEach { $0.orderOut(nil) }
            panels = NSScreen.screens.map(make)
            panels.forEach { ($0.contentView as? Light)?.rise() }
        } else {
            panels.forEach { ($0.contentView as? Light)?.fall() }
            let work = DispatchWorkItem { [weak self] in self?.panels.forEach { $0.orderOut(nil) }; self?.panels = [] }
            leaving = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: work)
        }
    }
    /// Un écran branché ou débranché.
    func replace() { guard shown else { return }; panels.forEach { $0.orderOut(nil) }; panels = NSScreen.screens.map(make); panels.forEach { ($0.contentView as? Light)?.rise(calm: true) } }

    private func make(_ screen: NSScreen) -> NSPanel {
        let f = screen.frame, frame = NSRect(x: f.minX, y: f.minY, width: f.width, height: Self.height)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: 29); panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false; panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = Light(frame: NSRect(origin: .zero, size: frame.size))
        panel.setFrame(frame, display: true)
        Spaces.float(panel)
        return panel
    }

    private final class Light: NSView {
        private let all = CALayer(), veil = CAGradientLayer(), line = CAGradientLayer(), sides = CAGradientLayer()
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            // La lumière part du bord et s'éteint sans qu'on voie où : la baisse ralentit en chemin.
            func fade(_ layer: CAGradientLayer, _ color: (CGFloat, CGFloat, CGFloat), _ strength: CGFloat, _ power: CGFloat, _ height: CGFloat) {
                let steps = (0...14).map { CGFloat($0) / 14 }
                layer.colors = steps.map { CGColor(srgbRed: color.0, green: color.1, blue: color.2, alpha: strength * pow(1 - $0, power)) }
                layer.locations = steps.map { NSNumber(value: Double($0)) }
                layer.startPoint = CGPoint(x: 0.5, y: 0); layer.endPoint = CGPoint(x: 0.5, y: 1)
                layer.frame = CGRect(x: 0, y: 0, width: frame.width, height: height)
                all.addSublayer(layer)
            }
            fade(veil, (1, 0.16, 0.20), 0.34, 2.6, 54)
            fade(line, (1, 0.36, 0.38), 0.80, 2.2, 9)
            // Un peu plus faible vers les coins : elle ne s'arrête pas net.
            sides.colors = [0.30, 0.72, 1, 1, 0.72, 0.30].map { CGColor(gray: 0, alpha: $0) }
            sides.locations = [0, 0.10, 0.30, 0.70, 0.90, 1]
            sides.startPoint = CGPoint(x: 0, y: 0.5); sides.endPoint = CGPoint(x: 1, y: 0.5)
            sides.frame = CGRect(origin: .zero, size: frame.size)
            all.anchorPoint = CGPoint(x: 0.5, y: 0); all.bounds = CGRect(origin: .zero, size: frame.size); all.position = CGPoint(x: frame.width / 2, y: 0)
            all.mask = sides; all.opacity = 0
            layer?.addSublayer(all)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        /// Elle monte, un peu plus vive un instant, puis se pose.
        func rise(calm: Bool = false) {
            let light = CAKeyframeAnimation(keyPath: "opacity"); light.values = calm || still ? [0, 1] : [0, 1, 1]; light.duration = calm || still ? 0.4 : 0.9
            all.opacity = 1; all.add(light, forKey: "lumiere")
            guard !calm, !still else { return }
            let up = CAKeyframeAnimation(keyPath: "transform.scale.y")
            up.values = [0.15, 1.75, 1]; up.keyTimes = [0, 0.36, 1]; up.duration = 1.15
            up.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
            all.masksToBounds = false; all.add(up, forKey: "montee")
        }
        func fall() {
            let from = all.presentation()?.opacity ?? all.opacity
            let out = CABasicAnimation(keyPath: "opacity"); out.fromValue = from; out.toValue = 0; out.duration = 0.55; out.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            all.opacity = 0; all.add(out, forKey: "lumiere")
        }
    }
}
