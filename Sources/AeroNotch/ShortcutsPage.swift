import SwiftUI
import NotchCore

/// La page des raccourcis : un trackpad dessiné, dont on choisit un coin ou un bord, puis le geste, puis l'action.
struct ShortcutsPage: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var pad: PadModel

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            VStack(spacing: 13) {
                Surface(pad: pad).frame(width: 236, height: 146)
                Ways(pad: pad)
                Text(hint).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.68)).contentTransition(.opacity).fixedSize()
            }
            Choices(pad: pad).id(pad.way(pad.zone) == .slide).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 24).padding(.trailing, 16).padding(.top, 16).frame(maxHeight: .infinity, alignment: .top)
        .animation(.easeOut(duration: 0.18), value: pad.zone)
        .onAppear { Pad.shared.watch(true) }.onDisappear { Pad.shared.watch(false); pad.finger = nil }
        .task { await pad.readMine() }.task { await pad.readApps() }
    }
    private var hint: String {
        switch (pad.zone.isCorner, pad.way(pad.zone)) {
        case (_, .slide): "Glisse un doigt le long du bord"
        case (true, .twice): "Touche deux fois le coin"
        case (true, .thrice): "Touche trois fois le coin"
        case (false, _): "Touche deux fois contre le bord"
        }
    }

    // MARK: Le geste

    private struct Ways: View {
        @ObservedObject var pad: PadModel
        @Namespace private var space
        var body: some View {
            let corner = pad.zone.isCorner, now = pad.way(pad.zone)
            HStack(spacing: 0) {
                ForEach(corner ? [Way.twice, .thrice] : [.slide, .twice], id: \.self) { way in
                    let on = way == now
                    Button { withAnimation(.spring(duration: 0.32, bounce: 0.2)) { pad.look(at: Place(pad.zone, way)) } } label: {
                        Text(way.name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white.opacity(on ? 1 : 0.62)).frame(width: 92, height: 26)
                            .background { if on { Capsule().fill(.white.opacity(0.22)).matchedGeometryEffect(id: "choix", in: space) } }.contentShape(Capsule())
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(2).background(Capsule().fill(.white.opacity(0.09)))
        }
    }

    // MARK: Le dessin

    private struct Surface: View {
        @ObservedObject var pad: PadModel
        var body: some View {
            GeometryReader { space in
                let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
                ZStack {
                    shape.fill(LinearGradient(colors: [.white.opacity(0.13), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                    // Le vrai doigt, en direct.
                    if let f = pad.finger {
                        Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0.25), .clear], center: .center, startRadius: 2, endRadius: 17)).frame(width: 34, height: 34)
                            .position(x: min(1, max(0, f.x)) * space.size.width, y: (1 - min(1, max(0, f.y))) * space.size.height).transition(.opacity)
                    }
                    ForEach(Zone.corners, id: \.self) { zone in Spot(pad: pad, zone: zone).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: place(zone)).padding(9) }
                    ForEach(Zone.edges, id: \.self) { zone in Spot(pad: pad, zone: zone).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: place(zone)).padding(6) }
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
            let act = pad.act(Place(zone, pad.way(zone))), here = pad.zone == zone, lit = pad.lit == zone, off = act == .none
            let shape = RoundedRectangle(cornerRadius: zone.isCorner ? 12 : 10, style: .continuous)
            Button { withAnimation(.spring(duration: 0.3, bounce: 0.25)) { pad.look(at: zone) } } label: {
                ZStack {
                    shape.fill(act.tone.opacity(lit ? 0.85 : here ? 0.42 : over ? 0.26 : off ? 0.05 : 0.15))
                    if here { shape.strokeBorder(act.tone.opacity(0.95), lineWidth: 1.4) }
                    if off { Capsule().fill(.white.opacity(0.35)).frame(width: 9, height: 2) }
                    else { ActIcon(act: act, size: zone.isCorner ? 16 : 12, color: here || lit ? .white : act.tone) }
                }
                .frame(width: zone.isCorner ? 44 : zone.upright ? 24 : 78, height: zone.isCorner ? 40 : zone.upright ? 40 : 24)
                .shadow(color: act.tone.opacity(lit ? 0.9 : 0), radius: 9).contentShape(shape)
            }
            .buttonStyle(Squeeze()).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over).animation(.easeOut(duration: 0.25), value: lit)
            .help("\(zone.name) : \(act.name)").accessibilityLabel("\(zone.name) : \(act.name)")
        }
    }

    // MARK: Le choix

    private struct Choices: View {
        @ObservedObject var pad: PadModel
        private var chosen: Act { pad.act(pad.place) }
        private var groups: [Act.Group] { Act.Group.allCases.filter { $0 != .mine || !pad.mine.isEmpty } }
        private var acts: [Act] {
            if pad.way(pad.zone) == .slide { return Act.sliders }
            switch pad.group { case .apps: return pad.apps; case .mine: return pad.mine; default: return Act.list(pad.group) }
        }
        var body: some View {
            let sliding = pad.way(pad.zone) == .slide
            VStack(alignment: .leading, spacing: 11) {
                Current(pad: pad)
                if !sliding {
                    HStack(spacing: 0) { ForEach(groups, id: \.self) { one in Chip(group: one, on: one == pad.group, holds: one == chosen.group) { withAnimation(.easeOut(duration: 0.18)) { pad.group = one } }.frame(maxWidth: .infinity) } }
                }
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            if !sliding { Text(pad.group.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.58)).padding(.leading, 9).padding(.bottom, 4) }
                            // Un clic sur l'action cochée la décoche.
                            ForEach(acts) { act in Row(act: act, on: act.id == chosen.id) { one in withAnimation(.spring(duration: 0.3, bounce: 0.2)) { pad.set(one.id == chosen.id ? .none : one) } } }
                        }.padding(.bottom, 22)
                    }
                    .scrollIndicators(.never)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .onAppear { show(reader) }
                    .onChange(of: pad.place) { show(reader) }
                    .onChange(of: pad.apps) { show(reader) }
                    .id(pad.group)
                }
            }
        }
        private func show(_ reader: ScrollViewProxy) { let id = chosen.id; DispatchQueue.main.async { reader.scrollTo(id, anchor: .center) } }
    }
    /// Ce que fait l'endroit choisi, et de quoi l'enlever.
    private struct Current: View {
        @ObservedObject var pad: PadModel
        @State private var over = false
        var body: some View {
            let act = pad.act(pad.place), off = act == .none, shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            HStack(spacing: 10) {
                if off { Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.5)).frame(width: 26) }
                else { ActIcon(act: act, size: 16).frame(width: 26) }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(pad.zone.name).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.white.opacity(0.62)).lineLimit(1)
                        Spacer(minLength: 0)
                        if !off {
                            Button { withAnimation(.spring(duration: 0.32, bounce: 0.2)) { pad.set(.none) } } label: {
                                Text("Enlever").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Color(red: 1, green: 0.66, blue: 0.62)).fixedSize()
                                    .padding(.horizontal, 9).frame(height: 21).background(Capsule().fill(Color(red: 1, green: 0.30, blue: 0.28).opacity(over ? 0.42 : 0.25))).contentShape(Capsule())
                            }.buttonStyle(Squeeze()).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over).accessibilityLabel("Enlever \(act.name)").transition(.scale(scale: 0.8).combined(with: .opacity))
                        }
                    }.frame(height: 21)
                    Text(off ? "Choisis une action" : act.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(off ? 0.7 : 1)).lineLimit(1).minimumScaleFactor(0.8)
                }.contentTransition(.opacity)
            }
            .padding(.leading, 9).padding(.trailing, 9).frame(maxWidth: .infinity, alignment: .leading).frame(height: 54)
            .background { if off { shape.strokeBorder(.white.opacity(0.24), style: StrokeStyle(lineWidth: 1, dash: [4, 4])) } else { shape.fill(act.tone.opacity(0.15)) } }
        }
    }
    private struct Chip: View {
        let group: Act.Group
        let on: Bool
        /// L'action choisie est dans cette famille.
        let holds: Bool
        let pick: () -> Void
        @State private var over = false
        var body: some View {
            Button(action: pick) {
                Image(systemName: group.symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(on ? .white : Color(group.rgb).opacity(over ? 1 : 0.8))
                    .frame(width: 26, height: 26).background(RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(on ? Color(group.rgb).opacity(0.42) : .white.opacity(over ? 0.12 : 0))).contentShape(Rectangle())
                    .overlay(alignment: .bottom) { if holds, !on { Circle().fill(.white.opacity(0.85)).frame(width: 3.5, height: 3.5).offset(y: 3) } }
            }.buttonStyle(Squeeze()).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over).help(group.name).accessibilityLabel(group.name).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
    private struct Row: View {
        let act: Act
        let on: Bool
        let pick: (Act) -> Void
        @State private var over = false
        var body: some View {
            Button { pick(act) } label: {
                HStack(spacing: 9) {
                    ActIcon(act: act, size: 13).frame(width: 22)
                    Text(act.name).font(.system(size: 13, weight: on ? .semibold : .medium)).foregroundStyle(.white.opacity(on || over ? 1 : 0.82)).lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 0)
                    if on { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(act.tone) }
                }
                .padding(.horizontal, 8).frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 9.5, style: .continuous).fill(on ? act.tone.opacity(0.20) : .white.opacity(over ? 0.10 : 0)))
                .contentShape(Rectangle())
            }.buttonStyle(.plain).onHover { over = $0 }.id(act.id).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
