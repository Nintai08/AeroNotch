import AppKit
import SwiftUI

/// Le verre le plus transparent de macOS : net au centre, il ne déforme que les bords, comme une goutte.
/// Apple ne le propose pas aux apps (le style « clear » officiel floute tout) : c'est la variante n° 11 de
/// NSGlassEffectView, trouvée en les photographiant toutes sur macOS 26.5. Si elle disparaît un jour, on retombe sur « clear ».
struct LiquidGlass: NSViewRepresentable, Animatable {
    var radius: CGFloat
    var animatableData: CGFloat { get { radius } set { radius = newValue } }

    func makeNSView(context: Context) -> NSGlassEffectView {
        let glass = NSGlassEffectView()
        glass.style = .clear
        let set = NSSelectorFromString("set_variant:")
        if glass.responds(to: set) {
            typealias Setter = @convention(c) (NSObject, Selector, Int) -> Void
            unsafeBitCast(glass.method(for: set), to: Setter.self)(glass, set, 11)
        }
        glass.cornerRadius = radius
        return glass
    }
    func updateNSView(_ glass: NSGlassEffectView, context: Context) { if glass.cornerRadius != radius { glass.cornerRadius = radius } }
}
