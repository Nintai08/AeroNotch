import SwiftUI
import NotchCore

extension Level {
    var rgb: RGB {
        switch kind {
        case .brightness: RGB(1, 0.86, 0.46)
        case .keyboard: RGB(0.60, 0.88, 1)
        case .track: RGB(1, 0.50, 0.66)
        case .mic: RGB(0.50, 0.90, 0.72)
        case .volume: ears && value >= Ears.loud - 0.001 ? RGB(1, 0.62, 0.26) : RGB(1, 1, 1)
        }
    }
    var color: Color { muted ? .white.opacity(0.35) : Color(rgb) }
}
struct LevelIcon: View {
    let level: Level
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let light = level.kind == .brightness || level.kind == .keyboard
        Image(systemName: level.symbol, variableValue: light || level.symbol != "speaker.wave.3.fill" ? 1 : level.value)
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(level.color)
            // Le soleil grandit et tourne avec la lumière.
            .scaleEffect(light ? 0.78 + 0.34 * level.value : 1).rotationEffect(.degrees(level.kind == .brightness && !still ? 120 * level.value : 0))
            .contentTransition(.symbolEffect(.replace))
    }
}

/// La barre de volume ou de luminosité, sous l'encoche.
struct LevelView: View {
    let level: Level
    var sliding = false
    var slide: (Double?) -> Void = { _ in }
    @State private var over = false
    @Environment(\.accessibilityReduceMotion) private var still
    private var color: Color { level.color }

    var body: some View {
        HStack(spacing: 11) {
            LevelIcon(level: level).frame(width: 24)
            GeometryReader { space in
                let width = max(level.value > 0.001 ? 7 : 0, space.size.width * level.value)
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.17))
                    Capsule().fill(color.opacity(0.75)).frame(width: width).blur(radius: 7).opacity(level.muted ? 0 : 0.35 + 0.5 * level.value)
                    Capsule().fill(color).frame(width: width)
                }
            }
            .frame(height: sliding ? 11 : over ? 9 : 7)
            // Au bout de la course, un petit rebond dit qu'il n'y a plus rien.
            .phaseAnimator([1.0, 1.035, 1.0], trigger: level.bump) { bar, stretch in bar.scaleEffect(x: still ? 1 : stretch, y: still ? 1 : 2 - stretch, anchor: level.value > 0.5 ? .leading : .trailing) } animation: { _ in .spring(duration: 0.16, bounce: 0.3) }
            // Toute la hauteur se prend à la souris, pas seulement le trait.
            .frame(maxHeight: .infinity)
            .overlay {
                GeometryReader { space in
                    Color.clear.contentShape(Rectangle()).onHover { over = $0 }
                        .gesture(DragGesture(minimumDistance: 0).onChanged { slide(min(1, max(0, $0.location.x / space.size.width))) }.onEnded { _ in slide(nil) })
                }
            }
            Text(level.text).font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white.opacity(level.muted ? 0.5 : 0.95))
                .contentTransition(.numericText(value: level.value)).lineLimit(1).fixedSize().frame(width: level.kind == .track ? 42 : 27, alignment: .trailing)
        }
        // Sous le doigt, la barre suit sans traîner.
        .animation(still ? nil : sliding ? .linear(duration: 0.05) : .spring(duration: 0.26, bounce: 0.12), value: level)
        .animation(still ? nil : .spring(duration: 0.28, bounce: 0.3), value: sliding).animation(.easeOut(duration: 0.14), value: over)
        .padding(.leading, 15).padding(.trailing, 18)
        .accessibilityElement(children: .ignore).accessibilityLabel(level.name + " " + level.text + (level.kind == .track ? "" : " %"))
        .accessibilityAdjustableAction { way in slide(min(1, max(0, level.value + (way == .increment ? 0.0625 : -0.0625)))); slide(nil) }
    }
}
