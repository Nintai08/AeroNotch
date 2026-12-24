import SwiftUI
import NotchCore

let claudeCoral = Color(red: 0.93, green: 0.55, blue: 0.42)

/// L'étoile tourne tant que ce Claude travaille.
struct Spark: View {
    let state: ClaudeSession.State
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Turning(symbol: state == .waiting ? "questionmark" : "asterisk", size: size,
                color: state == .working ? NSColor(claudeCoral) : state == .waiting ? .systemYellow : .white.withAlphaComponent(0.4), turning: state == .working && !still)
            .frame(width: size + 4, height: size + 4).accessibilityHidden(true)
    }
}

/// Tournée par la carte graphique : une animation SwiftUI sans fin coûtait un quart de cœur.
private struct Turning: NSViewRepresentable {
    let symbol: String
    let size: CGFloat
    let color: NSColor
    let turning: Bool

    final class Star: NSView {
        let star = CALayer()
        var shown = ""
        override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.addSublayer(star); star.contentsGravity = .center }
        required init?(coder: NSCoder) { fatalError() }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func layout() {
            super.layout()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            star.bounds = CGRect(origin: .zero, size: bounds.size); star.position = CGPoint(x: bounds.midX, y: bounds.midY)
            CATransaction.commit()
        }
        // Une vue retirée puis remise perd ses animations.
        var turning = false { didSet { if turning != oldValue { spin() } } }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); spin() }
        private func spin() {
            star.removeAnimation(forKey: "tour")
            guard turning, window != nil else { return }
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0; turn.toValue = -2 * Double.pi; turn.duration = 5; turn.repeatCount = .infinity; turn.isRemovedOnCompletion = false
            // Une étoile qui tourne lentement n'a pas besoin de 120 images par seconde.
            turn.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 60, preferred: 30)
            star.add(turn, forKey: "tour")
        }
    }
    func makeNSView(context: Context) -> Star { Star() }
    func updateNSView(_ view: Star, context: Context) {
        let key = "\(symbol) \(size) \(color)"
        if view.shown != key {
            view.shown = key
            let scale: CGFloat = 2, look = NSImage.SymbolConfiguration(pointSize: size, weight: .bold).applying(.init(paletteColors: [color]))
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(look) {
                CATransaction.begin(); CATransaction.setDisableActions(true)
                view.star.contents = image.layerContents(forContentsScale: scale); view.star.contentsScale = scale
                CATransaction.commit()
            }
        }
        view.turning = turning
    }
}

/// De chaque côté de l'encoche quand il n'y a rien d'autre : l'étoile, et combien travaillent.
struct ClaudeIdle: View {
    @ObservedObject var claudes: Claudes
    var body: some View {
        HStack(spacing: 0) {
            Spark(state: .working, size: 12.5).frame(width: 38)
            Spacer(minLength: 0)
            Text("\(max(1, claudes.active.count))").font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(claudeCoral)
                .contentTransition(.numericText()).animation(.easeOut(duration: 0.25), value: claudes.active.count).frame(width: 38)
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(claudes.active.count) Claude au travail")
    }
}

/// À droite de l'encoche : Claude, seulement s'il tourne, et masquer.
struct Corner: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var claudes: Claudes
    var body: some View {
        HStack(spacing: 4) {
            if !claudes.windows.isEmpty {
                let here = model.page == .claude
                Button { model.show(here ? .music : .claude) } label: {
                    HStack(spacing: 4) {
                        Spark(state: claudes.working > 0 ? .working : .idle, size: 11)
                        // Ceux qui travaillent, pas les fenêtres ouvertes.
                        if claudes.working > 0 { Text("\(claudes.working)").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(here ? 1 : 0.8)).contentTransition(.numericText()) }
                    }
                    .frame(width: 42, height: 23).background { Capsule().fill(here ? AnyShapeStyle(claudeCoral.opacity(0.38)) : AnyShapeStyle(.white.opacity(0.1))) }.contentShape(Capsule())
                }
                .buttonStyle(.plain).help("Mes Claude").accessibilityLabel("Claude, \(claudes.working) au travail")
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            Button(action: model.hide) {
                Image(systemName: "eye.slash.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.5)).frame(width: 30, height: 23).contentShape(Capsule())
            }.buttonStyle(.plain).help("Masquer, jusqu’à ce que la souris repasse sur l’encoche").accessibilityLabel("Masquer l’encoche")
        }
        .animation(.spring(duration: 0.35, bounce: 0.25), value: claudes.windows.isEmpty)
    }
}

struct ClaudePage: View {
    @ObservedObject var claudes: Claudes

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Text("\(claudes.windows.count)").font(.system(size: 34, weight: .semibold, design: .rounded)).foregroundStyle(.white).contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 1) {
                    Text(claudes.windows.count > 1 ? "Claude ouverts" : "Claude ouvert").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    Text(summary).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.white.opacity(0.68))
                }
                Spacer(minLength: 0)
                total(memoryText(claudes.memory), "mémoire").frame(width: Self.memoryWidth, alignment: .trailing)
                total(claudes.watts.map(wattText) ?? "…", "énergie").frame(width: Self.wattWidth, alignment: .trailing)
            }.padding(.leading, 24).padding(.trailing, 26 + Self.stopWidth).frame(height: 54)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(claudes.windows) { window in
                        Row(window: window, mostMemory: claudes.windows.map(\.memory).max() ?? 1, mostWatts: max(0.5, claudes.windows.compactMap(\.watts).max() ?? 0.5), stop: claudes.stops[window.id], halt: { claudes.stop(window) }) { claudes.show(window) }
                    }
                }.padding(.horizontal, 14)
            }
            .scrollIndicators(.never).scrollDisabled(claudes.windows.count <= 4)
            .animation(.spring(duration: 0.4, bounce: 0.15), value: claudes.windows.map(\.id))
        }.padding(.bottom, 14)
    }
    static let memoryWidth: CGFloat = 62, wattWidth: CGFloat = 52, stopWidth: CGFloat = 34

    private var summary: String {
        let on = claudes.working, asks = claudes.windows.filter { $0.session.state == .waiting }.count, off = claudes.windows.count - on - asks
        return [on > 0 ? (on == 1 ? "1 travaille" : "\(on) travaillent") : nil, asks > 0 ? (asks == 1 ? "1 attend" : "\(asks) attendent") : nil, off > 0 ? "\(off) au repos" : nil].compactMap { $0 }.joined(separator: ", ")
    }
    private func total(_ value: String, _ label: String) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(value).font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white).contentTransition(.numericText())
            Text(label).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.white.opacity(0.6))
        }.lineLimit(1).fixedSize()
    }

    private struct Row: View {
        let window: Claudes.Window
        let mostMemory: UInt64
        let mostWatts: Double
        let stop: Claudes.Stop?
        let halt: () -> Void
        let open: () -> Void
        @State private var over = false
        @State private var near = false

        var body: some View {
            let active = window.session.state != .idle
            Button(action: open) {
                HStack(spacing: 10) {
                    Spark(state: window.session.state, size: 15).frame(width: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(window.session.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(active ? 1 : 0.75)).lineLimit(1).truncationMode(.tail)
                        TimelineView(.periodic(from: .now, by: 1)) { time in
                            Text(stop?.text ?? window.session.text(at: time.date.timeIntervalSince1970) + (window.heavy.map { " avec \($0)" } ?? "")).font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(active ? claudeCoral : .white.opacity(0.55)).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                    gauge(memoryText(window.memory), Double(window.memory) / Double(max(1, mostMemory)), .white.opacity(0.75)).frame(width: ClaudePage.memoryWidth, alignment: .trailing)
                    gauge(window.watts.map(wattText) ?? "…", (window.watts ?? 0) / mostWatts, claudeCoral).frame(width: ClaudePage.wattWidth, alignment: .trailing)
                }
                .padding(.leading, 9).padding(.trailing, 12 + ClaudePage.stopWidth).frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(.white.opacity(over ? 0.2 : active ? 0.12 : 0.06)))
                .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over)
            .help("Aller à cette fenêtre")
            .overlay(alignment: .trailing) { if window.session.state == .working { button.padding(.trailing, 9).transition(.scale(scale: 0.6).combined(with: .opacity)) } }
            .animation(.spring(duration: 0.3, bounce: 0.2), value: window.session.state)
        }
        /// Le même carré que dans Claude : il interrompt, il ne ferme rien.
        private var button: some View {
            Button(action: halt) {
                Image(systemName: "stop.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(red: 1, green: 0.66, blue: 0.62)).frame(width: 26, height: 26)
                    .background(Circle().fill(Color(red: 1, green: 0.30, blue: 0.28).opacity(near ? 0.45 : 0.24))).contentShape(Circle())
            }.buttonStyle(Squeeze()).disabled(stop == .asked).opacity(stop == .asked ? 0.4 : 1).onHover { near = $0 }.animation(.easeOut(duration: 0.14), value: near)
                .help("Arrêter ce qu’il fait, sans fermer sa fenêtre").accessibilityLabel("Arrêter \(window.session.name)")
        }
        private func gauge(_ text: String, _ part: Double, _ color: Color) -> some View {
            VStack(alignment: .trailing, spacing: 4) {
                Text(text).font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white.opacity(0.92)).lineLimit(1).fixedSize().contentTransition(.numericText())
                Capsule().fill(.white.opacity(0.16)).frame(width: 42, height: 3).overlay(alignment: .leading) { Capsule().fill(color).frame(width: max(3, 42 * min(1, max(0, part)))) }
            }.animation(.easeOut(duration: 0.4), value: part)
        }
    }
}
