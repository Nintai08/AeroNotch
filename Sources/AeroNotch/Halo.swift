import AppKit
import SwiftUI
import NotchCore

/// L'effet d'un geste du trackpad : le même verre que l'encoche, là où le geste a eu lieu, et une lumière qui sort du bord de l'écran.
@MainActor
final class Halo {
    let model = HaloModel()
    private var panel: NSPanel?, leave: DispatchWorkItem?
    /// Essais : l'effet reste affiché.
    var frozen = false

    /// Des touches dans un coin, ou contre un bord.
    func show(_ act: Act, name: String? = nil, symbol: String? = nil, color: RGB? = nil, in zone: Zone) {
        place(zone)
        model.level = nil; model.bare = false; model.name = name ?? act.name; model.symbol = symbol ?? act.symbol; model.rgb = color ?? act.rgb
        model.icon = symbol == nil ? act.icon : nil; model.at = 0.5; model.touching = true
        appear(); fade(after: 1.15)
    }
    /// Une barre au bord. at : où est le doigt, de 0 à 1.
    func show(_ level: Level, at: Double, in zone: Zone) {
        if !model.shown || model.zone != zone || model.level == nil { place(zone); model.level = level; model.at = at; model.rgb = level.rgb; appear() }
        model.level = level; model.at = at; model.rgb = level.rgb; model.touching = true
        leave?.cancel()
    }
    func release() { withAnimation(.easeOut(duration: 0.35)) { model.touching = false }; fade(after: 0.85) }

    private func appear() {
        leave?.cancel()
        if model.shown, model.level == nil { model.pulse += 1 }
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.46, bounce: 0.28)) { model.shown = true }
    }
    private func fade(after time: Double) {
        leave?.cancel()
        guard !frozen else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            withAnimation(.easeIn(duration: 0.30)) { self.model.shown = false }
            let end = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
            self.leave = end
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: end)
        }
        leave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + time, execute: work)
    }
    private func place(_ zone: Zone) {
        // L'écran où est le pointeur.
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main else { return }
        let f = screen.frame, size: CGSize = zone.isCorner ? CGSize(width: 620, height: 460) : zone.upright ? CGSize(width: 420, height: f.height) : CGSize(width: f.width, height: 280)
        let x = [.topRight, .bottomRight, .right].contains(zone) ? f.maxX - size.width : f.minX, y = [.topLeft, .topRight, .top].contains(zone) ? f.maxY - size.height : f.minY
        if panel == nil {
            let new = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            new.level = NSWindow.Level(rawValue: 31); new.isOpaque = false; new.backgroundColor = .clear; new.hasShadow = false; new.ignoresMouseEvents = true
            new.hidesOnDeactivate = false; new.isReleasedWhenClosed = false; new.animationBehavior = .none
            new.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]; new.appearance = NSAppearance(named: .darkAqua)
            new.contentView = Bare(rootView: HaloView(model: model))
            panel = new
        }
        if model.zone != zone { var quiet = Transaction(); quiet.disablesAnimations = true; withTransaction(quiet) { model.shown = false; model.zone = zone } }
        model.size = size
        model.under = zone == .top ? screen.safeAreaInsets.top : 0
        panel?.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        if let panel { Spaces.float(panel) }
    }
    private final class Bare: NSHostingView<HaloView> { override var safeAreaInsets: NSEdgeInsets { NSEdgeInsets() } }
}

@MainActor
final class HaloModel: ObservableObject {
    @Published var zone: Zone = .left
    @Published var shown = false
    @Published var touching = false
    @Published var at = 0.5
    @Published var level: Level?
    @Published var name = ""
    @Published var symbol = ""
    @Published var icon: NSImage?
    /// La hauteur de l'encoche, quand le verre sort de derrière elle.
    @Published var under: CGFloat = 0
    @Published var rgb = RGB(1, 1, 1)
    @Published var pulse = 0
    /// La lumière seule : l'encoche montre déjà la barre.
    @Published var bare = false
    @Published var size = CGSize(width: 320, height: 900)
}

struct HaloView: View {
    @ObservedObject var model: HaloModel
    @Environment(\.accessibilityReduceMotion) private var still
    /// Le verre dépasse du bord : il semble en sortir.
    private static let lift: CGFloat = 44
    private var zone: Zone { model.zone }
    private var tone: Color { Color(model.rgb) }
    private var deep: Color { let v = Palette.deep(model.rgb).hsb; return Color(RGB(h: v.h, s: v.s * 0.9, b: v.b)) }
    private var onRight: Bool { [.topRight, .bottomRight, .right].contains(zone) }
    private var onTop: Bool { [.topLeft, .topRight, .top].contains(zone) }
    private var anchor: Alignment {
        switch zone {
        case .topLeft: .topLeading
        case .topRight: .topTrailing
        case .bottomLeft: .bottomLeading
        case .bottomRight: .bottomTrailing
        case .left: .leading
        case .right: .trailing
        case .top: .top
        case .bottom: .bottom
        }
    }
    /// Le bord d'où tout part.
    private var root: UnitPoint { UnitPoint(x: zone == .top || zone == .bottom ? 0.5 : onRight ? 1 : 0, y: zone.upright ? 0.5 : onTop ? 0 : 1) }
    private var tip: UnitPoint { UnitPoint(x: 1 - root.x, y: 1 - root.y) }

    var body: some View {
        ZStack(alignment: anchor) {
            light.opacity(model.shown ? 1 : 0)
            if !model.bare { pill }
            // Le trait de lumière passe devant : c'est de lui que sort le verre.
            if zone.isCorner { cornerLine.opacity(model.shown ? 1 : 0) }
        }
        .frame(width: model.size.width, height: model.size.height, alignment: anchor)
        .environment(\.colorScheme, .dark)
    }

    // MARK: La lumière

    @ViewBuilder private var light: some View {
        if zone.isCorner { cornerLight } else { edgeLight }
    }
    private var cornerLight: some View {
        let at = CGPoint(x: onRight ? model.size.width : 0, y: onTop ? 0 : model.size.height), open = model.shown && !still
        return ZStack {
            Circle().fill(RadialGradient(colors: [tone.opacity(0.85), tone.opacity(0.34), tone.opacity(0.10), .clear], center: .center, startRadius: 0, endRadius: 320)).frame(width: 640, height: 640).scaleEffect(open ? 1 : 0.35).position(at)
            // Deux traits de lumière partent du coin et courent le long des bords.
            ForEach([true, false], id: \.self) { flat in
                streak(flat: flat, long: flat ? 560 : 420, wide: 36).blur(radius: 13)
                .scaleEffect(x: flat && !open ? 0.12 : 1, y: !flat && !open ? 0.12 : 1).position(at)
            }
        }
        .keyframeAnimator(initialValue: 1.0, trigger: model.pulse) { view, glow in view.brightness(glow - 1) } keyframes: { _ in KeyframeTrack { LinearKeyframe(1.35, duration: 0.08); CubicKeyframe(1, duration: 0.35) } }
    }
    private var cornerLine: some View {
        let at = CGPoint(x: onRight ? model.size.width : 0, y: onTop ? 0 : model.size.height), open = model.shown && !still
        return ZStack {
            ForEach([true, false], id: \.self) { flat in
                ZStack {
                    streak(flat: flat, long: flat ? 520 : 390, wide: 16).blur(radius: 5).opacity(0.75)
                    streak(flat: flat, long: flat ? 520 : 390, wide: 5).blur(radius: 0.7)
                }.scaleEffect(x: flat && !open ? 0.12 : 1, y: !flat && !open ? 0.12 : 1).position(at)
            }
            Circle().fill(.white).frame(width: 46, height: 46).blur(radius: 12).position(at)
        }.allowsHitTesting(false)
    }
    private func streak(flat: Bool, long: CGFloat, wide: CGFloat) -> some View {
        Capsule().fill(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: tone.opacity(0.75), location: 0.32), .init(color: .white, location: 0.5), .init(color: tone.opacity(0.75), location: 0.68), .init(color: .clear, location: 1)],
                                      startPoint: flat ? .leading : .top, endPoint: flat ? .trailing : .bottom)).frame(width: flat ? long * 2 : wide, height: flat ? wide : long * 2)
    }
    private var edgeLight: some View {
        let long = zone.upright ? model.size.height : model.size.width, spot = zone.upright ? (1 - model.at) * long : model.at * long
        let side: CGFloat = zone.upright ? (onRight ? model.size.width : 0) : (onTop ? 0 : model.size.height)
        let at = zone.upright ? CGPoint(x: side, y: spot) : CGPoint(x: spot, y: side)
        let force = 0.45 + 0.55 * (model.level?.value ?? 1)
        func shape(_ along: CGFloat, _ out: CGFloat) -> CGSize { zone.upright ? CGSize(width: out, height: along) : CGSize(width: along, height: out) }
        let wide = shape(620, 300), core = shape(330, 24), line = shape(460, 4.5)
        return ZStack {
            // La lueur suit le doigt le long du bord, et grandit avec le niveau.
            Ellipse().fill(EllipticalGradient(colors: [tone.opacity(0.60 * force), tone.opacity(0.20 * force), .clear], center: .center)).frame(width: wide.width, height: wide.height).position(at)
            Ellipse().fill(tone).frame(width: core.width, height: core.height).blur(radius: 13).opacity(0.85 * force).position(at)
            Capsule().fill(LinearGradient(colors: [.clear, tone, .white, tone, .clear], startPoint: zone.upright ? .top : .leading, endPoint: zone.upright ? .bottom : .trailing)).frame(width: line.width, height: line.height).blur(radius: 0.7).position(at)
        }
        .opacity(model.touching ? 1 : 0.62)
        .animation(still ? nil : .spring(duration: 0.22, bounce: 0), value: model.at)
    }

    // MARK: Le verre

    private var seen: CGSize {
        if model.level == nil { return CGSize(width: min(300, 78 + ceil((model.name as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 14, weight: .semibold)]).width)), height: 62 + model.under) }
        return zone.upright ? CGSize(width: 62, height: 236) : CGSize(width: 280, height: 56)
    }
    private var pill: some View {
        let radius: CGFloat = 29, across = zone.isCorner || zone.upright, down = zone.isCorner || !zone.upright
        let full = CGSize(width: seen.width + (across ? Self.lift : 0), height: seen.height + (down ? Self.lift : 0))
        let push = CGSize(width: across ? (onRight ? 1 : -1) * Self.lift : 0, height: down ? (onTop ? -1 : 1) * Self.lift : 0)
        // Rangé derrière le bord avant d'apparaître.
        let away = CGSize(width: across ? (onRight ? 1 : -1) * seen.width : 0, height: down ? (onTop ? -1 : 1) * seen.height : 0)
        let hidden = !model.shown && !still
        return ZStack(alignment: anchor) {
            glass(radius).frame(width: full.width, height: full.height).offset(push)
            content.frame(width: seen.width, height: seen.height - (model.level == nil ? model.under : 0)).padding(.top, model.level == nil ? model.under : 0)
        }
        .frame(width: seen.width, height: seen.height, alignment: anchor)
        .offset(hidden ? away : .zero).opacity(model.shown ? 1 : 0)
    }
    private func glass(_ radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return ZStack {
            LiquidGlass(radius: radius)
            ZStack {
                // Comme dans l'encoche : du noir qui se dissout, puis plus que du verre.
                shape.fill(LinearGradient(stops: [.init(color: .black.opacity(0.92), location: 0), .init(color: .black.opacity(0.80), location: 0.5), .init(color: deep.opacity(0.72), location: 0.78), .init(color: deep.opacity(0.55), location: 1)], startPoint: root, endPoint: tip))
                    .padding(9).blur(radius: 9)
                // La lumière du bord traverse le verre.
                if zone.isCorner {
                    RadialGradient(colors: [tone.opacity(0.95), tone.opacity(0.32), .clear], center: UnitPoint(x: onRight ? 1 : 0, y: onTop ? 0 : 1), startRadius: 50, endRadius: 128)
                } else {
                    shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.9), location: 0.30), .init(color: tone.opacity(0.62), location: 0.40), .init(color: tone.opacity(0.14), location: 0.60), .init(color: .clear, location: 0.78)], startPoint: root, endPoint: tip)).blur(radius: 6).opacity(0.8)
                }
            }.mask(shape)
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.03), .white.opacity(0.26)], startPoint: .center, endPoint: tip), lineWidth: 0.7)
        }
    }

    // MARK: Le contenu

    @ViewBuilder private var content: some View {
        if let level = model.level {
            if zone.upright { Upright(level: level).padding(.vertical, 18) } else { LevelView(level: level, sliding: true).frame(height: 30).padding(.horizontal, 6) }
        } else {
            HStack(spacing: 10) {
                if let icon = model.icon { Image(nsImage: icon).resizable().interpolation(.high).frame(width: 30, height: 30) }
                else { Image(systemName: model.symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(tone).frame(width: 28).contentTransition(.symbolEffect(.replace)) }
                Text(model.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).lineLimit(1).fixedSize(horizontal: model.name.count < 26, vertical: false)
            }.padding(.horizontal, 18).shadow(color: .black.opacity(0.5), radius: 5)
        }
    }

    /// Une barre debout, qui se remplit par le bas.
    private struct Upright: View {
        let level: Level
        @Environment(\.accessibilityReduceMotion) private var still
        var body: some View {
            VStack(spacing: 10) {
                Text(level.text).font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white.opacity(level.muted ? 0.5 : 0.96)).fixedSize()
                GeometryReader { space in
                    ZStack(alignment: .bottom) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule().fill(level.color.opacity(0.75)).frame(height: space.size.height * level.value).blur(radius: 7).opacity(level.muted ? 0 : 0.35 + 0.5 * level.value)
                        Capsule().fill(level.color).frame(height: max(level.value > 0.001 ? 10 : 0, space.size.height * level.value))
                    }
                }.frame(width: 10)
                LevelIcon(level: level).frame(height: 20)
            }
            .shadow(color: .black.opacity(0.4), radius: 4)
            .animation(still ? nil : .linear(duration: 0.05), value: level.value)
        }
    }
}
