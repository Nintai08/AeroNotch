import SwiftUI
import NotchCore

/// La page des raccourcis : un trackpad dessiné, dont on touche les coins et les bords pour choisir ce qu'ils font.
struct ShortcutsPage: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var pad: PadModel

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 9) {
                Surface(pad: pad).frame(width: 196, height: 121)
                Text(pad.zone.isCorner ? "Touche deux fois un coin" : "Glisse un doigt le long d’un bord").font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.68)).contentTransition(.opacity).fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(pad.zone.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).contentTransition(.opacity).padding(.leading, 8)
                Choices(pad: pad).id(pad.zone.isCorner)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 17).padding(.trailing, 10).padding(.top, 10).frame(maxHeight: .infinity, alignment: .top)
        .animation(.easeOut(duration: 0.18), value: pad.zone)
        .onAppear { Pad.shared.watch(true) }.onDisappear { Pad.shared.watch(false); pad.finger = nil }
        .task { await pad.readMine() }
    }

    // MARK: Le dessin

    private struct Surface: View {
        @ObservedObject var pad: PadModel
        var body: some View {
            GeometryReader { space in
                let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
                ZStack {
                    shape.fill(LinearGradient(colors: [.white.opacity(0.13), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                    // Le vrai doigt, en direct.
                    if let f = pad.finger {
                        Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0.25), .clear], center: .center, startRadius: 2, endRadius: 17)).frame(width: 34, height: 34)
                            .position(x: min(1, max(0, f.x)) * space.size.width, y: (1 - min(1, max(0, f.y))) * space.size.height).transition(.opacity)
                    }
                    ForEach(Zone.corners, id: \.self) { zone in Spot(pad: pad, zone: zone).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: place(zone)).padding(7) }
                    ForEach(Zone.edges, id: \.self) { zone in Spot(pad: pad, zone: zone).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: place(zone)).padding(5) }
                    shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.30), .white.opacity(0.10)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8).allowsHitTesting(false)
                }.clipShape(shape)
            }
        }
        private func place(_ zone: Zone) -> Alignment {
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
    }
    private struct Spot: View {
        @ObservedObject var pad: PadModel
        let zone: Zone
        @State private var over = false
        var body: some View {
            let act = pad.act(zone), here = pad.zone == zone, lit = pad.lit == zone, off = act == .none
            let shape = RoundedRectangle(cornerRadius: zone.isCorner ? 11 : 9, style: .continuous)
            Button { withAnimation(.spring(duration: 0.3, bounce: 0.25)) { pad.zone = zone } } label: {
                ZStack {
                    shape.fill(act.tone.opacity(lit ? 0.85 : here ? 0.42 : over ? 0.26 : off ? 0.05 : 0.15))
                    if here { shape.strokeBorder(act.tone.opacity(0.95), lineWidth: 1.4) }
                    if off { Capsule().fill(.white.opacity(0.35)).frame(width: 9, height: 2) }
                    else { Image(systemName: act.symbol).font(.system(size: zone.isCorner ? 14 : 10.5, weight: .semibold)).foregroundStyle(here || lit ? .white : act.tone).contentTransition(.symbolEffect(.replace)) }
                }
                .frame(width: zone.isCorner ? 38 : zone.upright ? 20 : 66, height: zone.isCorner ? 34 : zone.upright ? 37 : 20)
                .shadow(color: act.tone.opacity(lit ? 0.9 : 0), radius: 9).contentShape(shape)
            }
            .buttonStyle(Squeeze()).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over).animation(.easeOut(duration: 0.25), value: lit)
            .help("\(zone.name) : \(act.name)").accessibilityLabel("\(zone.name) : \(act.name)")
        }
    }

    // MARK: Le choix

    private struct Choices: View {
        @ObservedObject var pad: PadModel
        var body: some View {
            let corner = pad.zone.isCorner, chosen = pad.act(pad.zone)
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach((corner ? Act.quick : Act.sliders) + [.none]) { Row(act: $0, on: $0.id == chosen.id, pick: pad.set) }
                        if corner, !pad.mine.isEmpty {
                            Text("App Raccourcis").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.55)).padding(.leading, 8).padding(.top, 8).padding(.bottom, 2)
                            ForEach(pad.mine) { Row(act: $0, on: $0.id == chosen.id, pick: pad.set) }
                        }
                    }.padding(.bottom, 14)
                }
                .scrollIndicators(.never)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .onAppear { reader.scrollTo(chosen.id, anchor: .center) }
                .onChange(of: pad.zone) { withAnimation(.easeOut(duration: 0.25)) { reader.scrollTo(pad.act(pad.zone).id, anchor: .center) } }
            }
        }
    }
    private struct Row: View {
        let act: Act
        let on: Bool
        let pick: (Act) -> Void
        @State private var over = false
        var body: some View {
            Button { pick(act) } label: {
                HStack(spacing: 7) {
                    Image(systemName: act.symbol).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(act.tone).frame(width: 20)
                    Text(act.name).font(.system(size: 12.5, weight: on ? .semibold : .medium)).foregroundStyle(.white.opacity(on || over ? 1 : 0.82)).lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 0)
                    if on { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(act.tone) }
                }
                .padding(.horizontal, 7).frame(height: 25)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? act.tone.opacity(0.20) : .white.opacity(over ? 0.10 : 0)))
                .contentShape(Rectangle())
            }.buttonStyle(.plain).onHover { over = $0 }.id(act.id).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
