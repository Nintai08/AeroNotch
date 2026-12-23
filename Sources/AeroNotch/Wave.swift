import SwiftUI

/// Les barres du son. L'animation tourne dans le système (Core Animation) : l'app ne travaille pas pendant que la musique joue.
struct Wave: NSViewRepresentable {
    let playing: Bool
    let color: Color

    func makeNSView(context: Context) -> Bars { Bars() }
    func updateNSView(_ view: Bars, context: Context) { view.set(playing: playing, color: NSColor(color), still: context.environment.accessibilityReduceMotion) }

    final class Bars: NSView {
        private let bars = (0..<5).map { _ in CALayer() }
        private var playing: Bool?
        private static let shapes: [[CGFloat]] = [[0.30, 0.75, 0.45, 0.90, 0.30], [0.55, 0.95, 0.40, 0.70, 0.55], [0.90, 0.45, 1.00, 0.55, 0.90], [0.45, 0.85, 0.60, 0.95, 0.45], [0.35, 0.60, 0.30, 0.80, 0.35]]
        private static let times: [Double] = [1.05, 0.86, 0.97, 0.79, 1.13]

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            bars.forEach { layer?.addSublayer($0) }
        }
        required init?(coder: NSCoder) { fatalError() }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func layout() {
            super.layout()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let width = bounds.width / 9
            for (i, bar) in bars.enumerated() {
                bar.bounds = CGRect(x: 0, y: 0, width: width, height: bounds.height)
                bar.position = CGPoint(x: width * (CGFloat(i) * 2 + 0.5), y: bounds.midY)
                bar.cornerRadius = width / 2
            }
            CATransaction.commit()
        }
        func set(playing now: Bool, color: NSColor, still: Bool) {
            bars.forEach { $0.backgroundColor = color.cgColor }
            let moving = now && !still
            guard moving != playing else { return }
            playing = moving
            for (i, bar) in bars.enumerated() {
                bar.removeAnimation(forKey: "son")
                let rest: CGFloat = now ? Self.shapes[i][1] : 0.2
                bar.transform = CATransform3DMakeScale(1, rest, 1)
                guard moving else { continue }
                let dance = CAKeyframeAnimation(keyPath: "transform.scale.y")
                dance.values = Self.shapes[i]
                dance.duration = Self.times[i]
                dance.repeatCount = .infinity
                dance.isRemovedOnCompletion = false
                dance.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4)
                bar.add(dance, forKey: "son")
            }
        }
    }
}
