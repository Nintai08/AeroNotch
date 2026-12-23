import SwiftUI
import NotchCore

/// Joue une fois, de 0 à 1. Toute l'animation se déduit de ce seul nombre : elle reste d'un bloc, et se photographie à l'instant voulu.
struct Played<Content: View>: View {
    static var seconds: Double { 2.1 }
    /// Pour les essais : figée à cet instant.
    let frozen: Double?
    @ViewBuilder let content: (Double) -> Content
    @State private var t = 0.0
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Clock(t: frozen ?? (still ? 1 : t), content: content).onAppear { withAnimation(.linear(duration: Self.seconds)) { t = 1 } }
    }
    private struct Clock: View, Animatable {
        var t: Double
        let content: (Double) -> Content
        var animatableData: Double { get { t } set { t = newValue } }
        var body: some View { content(t) }
    }
}

/// De 0 à 1 entre deux instants, en douceur.
private func ease(_ t: Double, _ from: Double, _ to: Double) -> Double { let x = min(1, max(0, (t - from) / (to - from))); return x * x * (3 - 2 * x) }
/// Arrive vite, dépasse un peu, se pose.
private func spring(_ t: Double, _ from: Double, _ to: Double) -> Double { let x = max(0, (t - from) / (to - from)); return x >= 1.6 ? 1 : 1 - exp(-5.2 * x) * cos(7.5 * x) }
/// Monte puis redescend.
private func bell(_ t: Double, _ from: Double, _ to: Double) -> Double { let x = min(1, max(0, (t - from) / (to - from))); return pow(sin(.pi * x), 2) }

/// La lumière qui court le long du verre. Chargeur : des bords vers le milieu, l'énergie entre. Appareil : du milieu vers les bords. Partage de connexion : elle traverse, du téléphone vers le Mac.
struct Current: View {
    let t: Double
    let color: Color
    let way: Way
    let radius, lift: CGFloat
    enum Way { case inward, outward, across }

    /// Quel morceau de cette moitié du contour est éclairé.
    private func lit(_ run: Double, right: Bool) -> (Double, Double) {
        switch way {
        case .inward: return (max(0, run * 1.45 - 0.45), min(1, run * 1.45))
        case .outward: return (1 - min(1, run * 1.45), 1 - max(0, run * 1.45 - 0.45))
        case .across:
            // Le contour entier va de 0 à 2 : la moitié gauche, puis la droite à rebours.
            let head = run * 2.7, tail = head - 0.7
            let (a, b) = right ? (2 - head, 2 - tail) : (tail, head)
            return (min(1, max(0, a)), min(1, max(0, b)))
        }
    }

    var body: some View {
        let inward = way == .inward, run = ease(t, 0.10, way == .across ? 0.66 : 0.56), burst = way == .across ? 0.6 * bell(t, 0.2, 0.6) : bell(t, inward ? 0.42 : 0.06, inward ? 0.95 : 0.5)
        GeometryReader { space in
            ZStack {
                ForEach([false, true], id: \.self) { right in
                    let side = Side(right: right, radius: radius, lift: lift)
                    let (tail, head) = lit(run, right: right)
                    side.trim(from: tail, to: head).stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 20, lineCap: .round)).blur(radius: 16)
                    side.trim(from: tail, to: head).stroke(color.opacity(0.8), style: StrokeStyle(lineWidth: 6, lineCap: .round)).blur(radius: 6)
                    side.trim(from: tail, to: head).stroke(.white.opacity(0.32), style: StrokeStyle(lineWidth: 2, lineCap: .round)).blur(radius: 2.6)
                }.opacity(1 - ease(t, way == .across ? 0.6 : 0.5, way == .across ? 0.78 : 0.72))
                Ellipse().fill(color.opacity(0.6 * burst)).frame(width: space.size.width * (0.35 + 0.55 * ease(t, 0.42, 0.95)), height: 58).blur(radius: 26).position(x: space.size.width / 2, y: space.size.height - 6)
            }
        }.blendMode(.plusLighter).allowsHitTesting(false)
    }

    /// Une moitié du contour, du haut jusqu'au milieu du bas.
    private struct Side: Shape {
        let right: Bool
        let radius, lift: CGFloat
        func path(in r: CGRect) -> Path {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: right ? r.maxX - x : r.minX + x, y: y) }
            var path = Path()
            path.move(to: at(1.5, r.minY + lift))
            path.addLine(to: at(1.5, r.maxY - radius))
            path.addQuadCurve(to: at(radius, r.maxY - 1.5), control: at(1.5, r.maxY - 1.5))
            path.addLine(to: CGPoint(x: r.midX, y: r.maxY - 1.5))
            return path
        }
    }
}

struct ArrivalView: View {
    let t: Double
    let notice: Notice
    let act: () -> Void
    private var color: Color { Color(notice.rgb) }
    private var charger: Bool { notice.kind == .power }
    private var alert: Bool { notice.kind == .problem }

    var body: some View {
        HStack(spacing: 13) {
            icon.frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 1) {
                line(notice.title, 14.5, .semibold, 1, 0.17)
                HStack(spacing: 4) {
                    if let open = notice.net?.isPublic { Image(systemName: open ? "lock.open.fill" : "lock.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(open ? Color.orange : .white.opacity(0.72)).opacity(ease(t, 0.23, 0.39)) }
                    if let share = notice.net?.share, share != .none { Image(systemName: share == .apple ? "iphone" : "smartphone").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.72)).opacity(ease(t, 0.23, 0.39)) }
                    line(notice.value, 12.5, .medium, 0.72, 0.23)
                }
            }
            .animation(.easeOut(duration: 0.3), value: notice.title).animation(.easeOut(duration: 0.3), value: notice.value)
            Spacer(minLength: 0)
            if let level = notice.level {
                let shown = charger ? level * ease(t, 0.16, 0.6) : level
                HStack(spacing: 7) {
                    Text("\(Int((shown * 100).rounded())) %").font(.system(size: charger ? 23 : 15, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(charger ? color : .white).fixedSize()
                    if !charger { ring(level, 3).frame(width: 17, height: 17) }
                }
                .opacity(charger ? ease(t, 0.12, 0.3) : 1).transition(.blurReplace)
            }
            if let net = notice.net { speed(net).transition(.blurReplace) }
            if let action = notice.action { let shown = ease(t, 0.3, 0.46); Pill(action, strong: true, action: act).opacity(shown).scaleEffect(0.8 + 0.2 * shown) }
        }
        .animation(.spring(duration: 0.45, bounce: 0.2), value: notice.level == nil)
        .accessibilityElement(children: notice.action == nil ? .ignore : .contain).padding(.leading, 17).padding(.trailing, notice.action == nil ? 20 : 15)
        .accessibilityLabel("\(notice.title), \(notice.value)\(notice.level.map { ", \(Int($0 * 100)) %" } ?? "")")
    }

    /// Le débit grimpe en direct pendant le test.
    private func speed(_ net: Notice.Net) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let mbps = net.mbps {
                let text = speedText(mbps)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(text.number).font(.system(size: 21, weight: .semibold, design: .rounded).monospacedDigit()).contentTransition(.numericText(value: mbps))
                    Text(text.unit).font(.system(size: 11.5, weight: .semibold, design: .rounded)).opacity(0.85)
                }.foregroundStyle(color)
            }
            if let ping = net.ping { Text("\(ping) ms").font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(.white.opacity(0.62)) }
        }.lineLimit(1).fixedSize().animation(.easeOut(duration: 0.2), value: net)
    }

    private func line(_ text: String, _ size: CGFloat, _ weight: Font.Weight, _ strength: Double, _ start: Double) -> some View {
        let shown = ease(t, start, start + 0.16)
        return Text(text).font(.system(size: size, weight: weight)).foregroundStyle(.white.opacity(strength)).lineLimit(1).contentTransition(.opacity)
            .opacity(shown).blur(radius: 5 * (1 - shown)).offset(x: -9 * (1 - shown))
    }

    /// Deux maillons, le téléphone et le Mac, qui glissent l'un vers l'autre et s'accrochent.
    private var links: some View {
        let join = spring(t, 0.12, 0.36), gap = 5.2 + 15 * (1 - join)
        func link(_ side: Double) -> some View { Capsule().stroke(.white, lineWidth: 3).frame(width: 18, height: 10.5).offset(x: side * gap) }
        return ZStack {
            Circle().fill(.white.opacity(0.75 * bell(t, 0.26, 0.5))).frame(width: 15, height: 15).blur(radius: 6)
            link(-1); link(1)
        }.rotationEffect(.degrees(-45)).frame(width: 46, height: 46).clipShape(Circle())
    }

    @ViewBuilder private var icon: some View {
        // Il descend de l'encoche, comme s'il venait de s'y brancher.
        let drop = spring(t, 0.05, 0.3), seen = ease(t, 0.05, 0.17)
        if charger {
            ZStack {
                Circle().fill(color.opacity(0.35 * bell(t, 0.5, 1))).blur(radius: 12).scaleEffect(1.5)
                ring((notice.level ?? 0) * ease(t, 0.16, 0.6), 4.5)
                Image(systemName: notice.symbol).font(.system(size: 19, weight: .bold)).foregroundStyle(color).scaleEffect(1 + 0.24 * bell(t, 0.52, 0.76))
            }
            .scaleEffect(0.35 + 0.65 * drop).offset(y: -34 * (1 - drop)).opacity(seen)
        } else {
            ZStack {
                ForEach(0..<3) { i in
                    let start = 0.2 + Double(i) * 0.12, wave = ease(t, start, start + 0.5)
                    Circle().stroke(color.opacity(0.75 * (1 - wave) * ease(t, start, start + 0.06)), lineWidth: 5).blur(radius: 2.5 + 4 * wave).scaleEffect(0.8 + 1.9 * wave)
                }
                Circle().fill(color.opacity(0.30))
                if notice.symbol == "personalhotspot" { links } else {
                    // Les arcs du Wi-Fi se remplissent deux fois, puis restent.
                    Image(systemName: notice.symbol, variableValue: notice.net == nil || t > 0.86 ? 1 : (max(0, t - 0.12) * 2.7).truncatingRemainder(dividingBy: 1)).font(.system(size: 21, weight: .medium)).foregroundStyle(.white).contentTransition(.symbolEffect(.replace))
                        .animation(.easeOut(duration: 0.3), value: notice.symbol)
                }
            }
            .scaleEffect(0.35 + 0.65 * drop).offset(y: -34 * (1 - drop)).opacity(seen)
            .overlay(alignment: .bottomTrailing) { if !alert, notice.net?.testing != true, notice.arrival != .warning {
                let done = spring(t, 0.42, 0.62)
                Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, Color(red: 0.20, green: 0.74, blue: 0.38)).font(.system(size: 16, weight: .bold))
                    .scaleEffect(max(0.01, done)).opacity(ease(t, 0.42, 0.48)).offset(x: 3, y: 2)
            } }
        }
    }
    private func ring(_ part: Double, _ width: CGFloat) -> some View {
        Circle().stroke(.white.opacity(0.2), lineWidth: width).overlay {
            Circle().trim(from: 0, to: part).stroke(charger ? color : part <= 0.2 ? .red : Color(red: 0.36, green: 0.86, blue: 0.48), style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90))
        }.padding(width / 2)
    }
}
