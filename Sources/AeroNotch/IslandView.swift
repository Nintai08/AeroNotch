import SwiftUI
import NotchCore

struct IslandView: View {
    @ObservedObject var model: IslandModel
    @Environment(\.accessibilityReduceMotion) private var still
    static let canvas = CGSize(width: Metrics.canvas.width, height: Metrics.canvas.height)
    /// Le verre dépasse au-dessus de l'écran : son bord du haut ne se voit pas, il semble sortir de l'encoche.
    private static let lift: CGFloat = 40

    private var m: Metrics { model.metrics }
    private var box: Metrics.Box { model.box }
    private var face: Face { model.face }
    /// La page du lecteur, avec quelque chose à lire.
    private var playing: Bool { face == .open && model.page == .music && model.track != nil }
    private var big: Bool { face == .announce || playing }

    var body: some View {
        ZStack(alignment: .top) {
            glass
            content.frame(width: box.width, height: box.height, alignment: .top)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: box.radius, bottomTrailingRadius: box.radius, style: .continuous))
            // L'encoche elle-même : cachée par la vraie sur l'écran, elle donne des bords nets au verre.
            UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9, style: .continuous).fill(.black)
                .frame(width: m.notch, height: m.bar).opacity(face == .idle ? 0 : 1)
        }
        .frame(width: Self.canvas.width, height: Self.canvas.height, alignment: .top)
        .environment(\.colorScheme, .dark)
        .animation(still ? .easeOut(duration: 0.18) : face == .idle || face == .compact || face == .claude ? .spring(duration: 0.42, bounce: 0.14) : .spring(duration: 0.5, bounce: 0.26), value: face)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.page)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.countdown == nil)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.activity?.page)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.focus == nil)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.stopwatch?.marks.isEmpty)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: model.claudeCount)
        .animation(.easeInOut(duration: 0.5), value: model.color)
    }

    // MARK: Le verre

    private var glass: some View {
        let shape = RoundedRectangle(cornerRadius: box.radius, style: .continuous), small = face == .compact || face == .claude || (face == .notice && model.notice?.wide != true)
        return ZStack {
            LiquidGlass(radius: box.radius)
            // Le noir coule de l'encoche, se réchauffe peu à peu de la couleur de la pochette, et s'efface avant les bords : là, il n'y a plus que du verre.
            ZStack {
                shape.fill(LinearGradient(stops: [.init(color: .black.opacity(0.94), location: 0), .init(color: .black.opacity(0.88), location: small ? 0.7 : (m.bar + Self.lift) / (box.height + Self.lift)),
                                                  .init(color: tint(0.22).opacity(dense ? 0.88 : 0.84), location: small ? 0.8 : 0.56), .init(color: tint(0.55).opacity(dense ? 0.85 : 0.76), location: small ? 0.9 : 0.76),
                                                  .init(color: tint(0.85).opacity(dense ? 0.78 : 0.62), location: 1)], startPoint: .top, endPoint: .bottom))
                    .padding(.horizontal, small ? 7 : 14).padding(.bottom, small ? 4 : 14)
                    .blur(radius: small ? 6 : 13)
                Ellipse().fill(.black.opacity(0.55)).frame(width: m.notch * 1.5, height: m.bar * 2.6).blur(radius: 18)
                    .position(x: box.width / 2, y: Self.lift + m.bar * 0.4)
                // Une lueur très étalée, sans contour visible.
                Ellipse().fill(tint(1.5).opacity(small ? 0 : 0.30)).frame(width: box.width * 0.72, height: box.height * 0.42).blur(radius: 38)
                    .position(x: box.width / 2, y: Self.lift + box.height * 0.80)
            }
            .mask(shape)
            if face == .notice, let notice = model.notice, notice.arrival != nil {
                Played(frozen: model.frozen) { Current(t: $0, color: Color(notice.rgb), way: notice.arrival == .charger ? .inward : notice.arrival == .hotspot ? .across : .outward, radius: box.radius, lift: Self.lift) }.id(notice.id).mask(shape).transition(.opacity)
            }
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.03), .white.opacity(0.22)], startPoint: .center, endPoint: .bottom), lineWidth: 0.7)
        }
        .frame(width: box.width, height: box.height + Self.lift)
        .offset(y: -Self.lift)
        .opacity(face == .idle ? 0 : 1)
    }

    /// La couleur de la pochette (ou de l'app qui envoie une notification), du noir (0) à sa teinte sombre (1) et au-delà. Neutre pour les alertes.
    private func tint(_ amount: Double) -> Color {
        let v = (face == .notice ? (model.notice.flatMap { $0.arrival == nil ? nil : Palette.deep($0.rgb) } ?? RGB(0.09, 0.09, 0.10)) : face == .message ? model.messageRGB : pageRGB ?? model.deepRGB).hsb
        return Color(RGB(h: v.h, s: v.s * 0.88, b: min(1, v.b * amount)))
    }
    /// Le minuteur et Claude ont leur couleur ; le reste suit la pochette.
    private var pageRGB: RGB? { face == .level ? (model.level?.kind == .brightness ? RGB(0.30, 0.22, 0.07) : model.level?.kind == .keyboard ? RGB(0.06, 0.20, 0.27) : model.level?.kind == .track ? RGB(0.27, 0.09, 0.16) : model.level?.kind == .mic ? RGB(0.06, 0.24, 0.17) : RGB(0.12, 0.12, 0.14)) : face == .claude ? Page.claude.glow : face == .open ? model.page.glow : nil }
    private var dense: Bool { face == .announce || face == .level || face == .notice || face == .message }

    // MARK: Le contenu

    private var content: some View {
        ZStack(alignment: .top) {
            if let track = model.track {
                cover.position(coverCenter)
                Wave(playing: track.playing, color: model.bright)
                    .frame(width: big ? 25 : 17, height: big ? 20 : 13)
                    .position(waveCenter)
                    .opacity(big || (face == .compact && model.activity == nil) ? 1 : 0)
            }
            if face == .level, let level = model.level { LevelView(level: level, sliding: model.sliding, slide: model.slide).frame(width: box.width, height: 26).padding(.top, m.bar).transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top))) }
            if face == .claude { ClaudeIdle(claudes: model.claudes).frame(height: m.bar).transition(.opacity) }
            if face == .compact, let activity = model.activity { compact(activity).transition(.opacity) }
            if big, let track = model.track {
                let from = (playing ? 32 : 30) + coverSize.width, width = box.width - (playing ? 72 : 68) - from
                Names(track: track, width: width)
                    .position(x: from + width / 2, y: coverCenter.y)
                    .transition(.blurReplace)
                    .id(track.key)
            }
            if face == .open {
                HStack(spacing: 0) {
                    Tabs(model: model, shelf: model.shelf)
                    Spacer(minLength: 0)
                    // Faute de place, le temps restant laisse la sienne à Claude : l'onglet des outils garde sa couleur.
                    if let activity = model.activity, model.page != activity.page, model.page != .tools, model.claudeCount == 0 { remaining(activity).padding(.trailing, 6).onTapGesture { model.show(activity.page) } }
                    Corner(model: model, claudes: model.claudes)
                }
                // Toujours à la même place, même quand la page est plus large : un onglet cliqué ne laisse jamais la souris dehors.
                .padding(.horizontal, 13).frame(width: Metrics.openWidth, height: m.bar).transition(.opacity)
                Group {
                    switch model.page {
                    case .music: player
                    case .files: FilesPage(model: model, shelf: model.shelf)
                    case .tools: ToolsPage(model: model, gauges: model.gauges)
                    case .timer: TimerPage(model: model)
                    case .stopwatch: StopwatchPage(model: model)
                    case .batteries: BatteriesPage(gauges: model.gauges)
                    case .memory: MemoryPage(gauges: model.gauges)
                    case .focus: FocusPage(model: model)
                    case .shortcuts: ShortcutsPage(model: model, pad: model.pad)
                    case .claude: ClaudePage(claudes: model.claudes)
                    }
                }
                .padding(.top, m.bar).transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top))).id(model.page)
            }
            if face == .notice, let notice = model.notice, notice.arrival != nil {
                Played(frozen: model.frozen) { ArrivalView(t: $0, notice: notice, act: model.act) }.id(notice.id).frame(width: box.width, height: 58).padding(.top, m.bar).transition(.opacity)
            } else if face == .notice, let notice = model.notice { NoticeView(notice: notice, metrics: m, width: box.width).transition(.opacity) }
            if face == .message, let message = model.message {
                MessageView(message: message, icon: model.messageIcon).padding(.top, m.bar - 2).padding(.bottom, 6).onTapGesture(perform: model.openMessage)
                    .transition(.blurReplace).id(message.id)
            }
            if face == .drop { DropView(side: model.dropSide, color: model.bright).padding(.top, m.bar + 6).padding([.horizontal, .bottom], 16).transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top))) }
            if face == .note { NoteView(model: model).padding(.top, m.bar + 6).padding([.horizontal, .bottom], 14).transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top))) }
        }
    }

    private var player: some View {
        VStack(spacing: 0) {
            if let track = model.track {
                Group {
                    if track.controllable { Progress(track: track, color: model.bright, seek: model.seek) }
                    else { Text("Ce lecteur ne donne ni durée ni commandes").font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.6)).frame(height: 16) }
                }.padding(.horizontal, 20)
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    shortcuts(.leading)
                    Spacer(minLength: 0)
                    if track.controllable { transport(track) } else { Pill("Ouvrir", symbol: "arrow.up.forward.app", action: model.openPlayer) }
                    Spacer(minLength: 0)
                    shortcuts(.trailing)
                }.padding(.horizontal, 18)
            } else {
                Spacer(minLength: 0)
                HStack(spacing: 0) { ForEach(Shortcut.allCases) { labelled($0).frame(maxWidth: .infinity) } }.padding(.horizontal, 22)
            }
        }.padding(.top, model.track == nil ? 0 : 82).padding(.bottom, model.track == nil ? 14 : 15)
    }

    private func remaining(_ a: IslandModel.Activity) -> some View {
        TimelineView(.periodic(from: .now, by: a.paused ? 60 : 0.5)) { time in
            Text(a.text(at: time.date.timeIntervalSince1970)).font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(a.page.tone.opacity(a.paused ? 0.55 : 1)).fixedSize()
        }
    }
    private func compact(_ a: IslandModel.Activity) -> some View {
        HStack(spacing: 0) {
            if model.track?.playing != true {
                Group {
                    if a.page == .focus { Image(systemName: "moon.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(a.page.tone) }
                    else { TimelineView(.periodic(from: .now, by: a.paused ? 60 : 1)) { time in Ring(part: a.part(at: time.date.timeIntervalSince1970), width: 3, color: a.page.tone).frame(width: 18, height: 18) } }
                }.frame(width: 58)
            }
            Spacer(minLength: 0)
            remaining(a).frame(width: 58)
        }.frame(height: m.bar)
    }

    // La pochette est toujours la même vue : elle glisse et grandit d'un visage à l'autre. Une vidéo garde son format large.
    private var wide: Bool { model.coverRatio > 1.3 }
    private var coverSize: CGSize {
        if playing { return wide ? CGSize(width: 100, height: 56) : CGSize(width: 60, height: 60) }
        if face == .announce { return wide ? CGSize(width: 82, height: 46) : CGSize(width: 48, height: 48) }
        return wide ? CGSize(width: 28, height: 17) : CGSize(width: 21, height: 21)
    }
    private var coverCenter: CGPoint {
        if playing { return CGPoint(x: 18 + coverSize.width / 2, y: m.bar + 10 + 30) }
        switch face {
        case .announce: return CGPoint(x: 16 + coverSize.width / 2, y: m.bar + 10 + 24)
        case .compact: return CGPoint(x: model.activity == nil ? 21 : 29, y: m.bar / 2)
        default: return CGPoint(x: box.width / 2 - m.notch / 2 + 14, y: m.bar / 2)
        }
    }
    private var waveCenter: CGPoint {
        if big { return CGPoint(x: box.width - 34, y: coverCenter.y) }
        return face == .compact ? CGPoint(x: box.width - 21, y: m.bar / 2) : CGPoint(x: box.width / 2 + m.notch / 2 - 14, y: m.bar / 2)
    }
    private var cover: some View {
        let size = coverSize, shape = RoundedRectangle(cornerRadius: size.height * 0.24, style: .continuous)
        return ZStack {
            if let image = model.cover { Image(nsImage: image).resizable().interpolation(.high).scaledToFill() }
            else { shape.fill(.white.opacity(0.14)); Image(systemName: "music.note").font(.system(size: size.height * 0.42, weight: .semibold)).foregroundStyle(.white.opacity(0.8)) }
        }
        .frame(width: size.width, height: size.height).clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
        .shadow(color: .black.opacity(big ? 0.35 : 0), radius: 8, y: 3)
        .scaleEffect(playing && model.track?.playing == false ? 0.92 : 1)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: model.track?.playing)
        .opacity(big || (face == .compact && (model.activity == nil || model.track?.playing == true)) ? 1 : 0)
        .onTapGesture(perform: model.openPlayer)
        .accessibilityLabel("Ouvrir le lecteur")
    }

    private func transport(_ track: Track) -> some View {
        HStack(spacing: 10) {
            Tap("backward.fill", size: 17, side: 38, label: "Précédent", action: model.previous)
            Tap(track.playing ? "pause.fill" : "play.fill", size: 25, side: 46, label: track.playing ? "Pause" : "Lecture", action: model.toggle)
            Tap("forward.fill", size: 17, side: 38, label: "Suivant", action: model.next)
        }
    }

    // MARK: Les raccourcis

    enum Shortcut: String, CaseIterable, Identifiable {
        case note, capture, mic, theme
        var id: String { rawValue }
    }
    private func symbol(_ s: Shortcut) -> String {
        switch s {
        case .note: return "square.and.pencil"
        case .capture: return "camera.viewfinder"
        case .mic: return model.muted == true ? "mic.slash.fill" : "mic.fill"
        case .theme: return model.dark ? "sun.max.fill" : "moon.fill"
        }
    }
    private func name(_ s: Shortcut) -> String {
        switch s {
        case .note: return "Note"
        case .capture: return "Capture"
        case .mic: return model.muted == true ? "Micro coupé" : "Micro"
        case .theme: return model.dark ? "Clair" : "Sombre"
        }
    }
    private func run(_ s: Shortcut) {
        switch s {
        case .note: model.writeNote()
        case .capture: model.capture()
        case .mic: model.toggleMic()
        case .theme: model.toggleDark()
        }
    }
    private func round(_ s: Shortcut, _ side: CGFloat) -> some View {
        Tap(symbol(s), size: side * 0.42, side: side, veil: true, tint: s == .mic && model.muted == true ? .red : nil, label: name(s)) { run(s) }
            .disabled(s == .mic && model.muted == nil)
    }
    private func shortcuts(_ edge: HorizontalEdge) -> some View {
        HStack(spacing: 8) { ForEach(edge == .leading ? [Shortcut.note, .capture] : [.mic, .theme]) { round($0, 32) } }
    }
    private func labelled(_ s: Shortcut) -> some View {
        VStack(spacing: 5) {
            round(s, 42)
            Text(name(s)).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.white.opacity(0.78))
        }
    }
}

// MARK: - Morceaux de l'interface

/// Un bouton sans cadre, ou posé sur un voile clair. Jamais verre sur verre : ça fait des taches sombres.
struct Tap: View {
    let symbol: String
    var size, side: CGFloat
    var veil = false
    var tint: Color?
    let label: String
    let action: () -> Void
    @State private var over = false
    @Environment(\.isEnabled) private var enabled

    init(_ symbol: String, size: CGFloat, side: CGFloat, veil: Bool = false, tint: Color? = nil, label: String, action: @escaping () -> Void) {
        self.symbol = symbol; self.size = size; self.side = side; self.veil = veil; self.tint = tint; self.label = label; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .semibold)).foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace.downUp))
                .frame(width: side, height: side)
                .background { Circle().fill(tint.map { AnyShapeStyle($0.opacity(0.85)) } ?? AnyShapeStyle(.white.opacity(over ? 0.24 : veil ? 0.13 : 0))) }
                .contentShape(Circle())
        }
        .buttonStyle(Press()).opacity(enabled ? 1 : 0.35).onHover { over = $0 }
        .animation(.easeOut(duration: 0.14), value: over)
        .help(label).accessibilityLabel(label)
    }
    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.scaleEffect(configuration.isPressed ? 0.86 : 1).animation(.spring(duration: 0.25, bounce: 0.45), value: configuration.isPressed)
        }
    }
}

struct Names: View {
    let track: Track
    let width: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Marquee(text: track.title, font: .systemFont(ofSize: 15, weight: .semibold), width: width).foregroundStyle(.white)
            if !track.artist.isEmpty { Text(track.artist).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.72)).lineLimit(1) }
        }
        .frame(width: width, alignment: .leading).shadow(color: .black.opacity(0.3), radius: 3, y: 1)
    }
}

/// Un titre trop long défile une fois par boucle ; un titre court ne bouge pas.
struct Marquee: View {
    let text: String
    let font: NSFont
    let width: CGFloat
    @State private var moving = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let length = ceil((text as NSString).size(withAttributes: [.font: font]).width) + 1, gap: CGFloat = 44, long = length > width
        HStack(spacing: gap) {
            Text(text).fixedSize(horizontal: long && !still, vertical: true)
            if long && !still { Text(text).fixedSize().accessibilityHidden(true) }
        }
        .font(Font(font)).lineLimit(1)
        .offset(x: moving ? -(length + gap) : 0)
        .frame(width: width, alignment: .leading)
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, long ? .clear : .black], startPoint: .leading, endPoint: .trailing).frame(width: 18)
            }
        }
        .onAppear {
            guard long, !still else { return }
            withAnimation(.linear(duration: Double(length + gap) / 34).delay(2).repeatForever(autoreverses: false)) { moving = true }
        }
    }
}

struct Progress: View {
    let track: Track
    let color: Color
    let seek: (Double) -> Void
    @State private var dragged: Double?
    @State private var over = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: track.playing ? 0.5 : 60)) { time in
            let now = dragged ?? track.position(at: time.date.timeIntervalSince1970), known = track.duration > 0, room_: CGFloat = track.duration >= 3600 ? 54 : 40
            HStack(spacing: 9) {
                Text(clock(now)).frame(width: room_, alignment: .leading)
                GeometryReader { room in
                    let part = known ? now / track.duration : 0, thick: CGFloat = over || dragged != nil ? 8 : 5
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(color).frame(width: max(thick, room.size.width * part))
                    }
                    .frame(height: thick).frame(maxHeight: .infinity).contentShape(Rectangle())
                    .animation(.spring(duration: 0.25), value: thick)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { dragged = min(1, max(0, $0.location.x / room.size.width)) * track.duration }
                        .onEnded { _ in if let dragged { seek(dragged) }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dragged = nil } }, isEnabled: known)
                }
                .onHover { over = $0 && known }
                Text(known ? "-" + clock(track.duration - now) : "direct").frame(width: room_, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(.white.opacity(0.7))
        }.frame(height: 16)
    }
}

struct NoticeView: View {
    let notice: Notice
    let metrics: Metrics
    let width: CGFloat
    private var tint: Color { notice.kind == .problem ? .orange : notice.kind == .timer ? (notice.symbol == Page.focus.symbol ? Page.focus.tone : timerOrange) : (notice.level ?? 1) <= 0.2 ? .red : .white }

    var body: some View {
        if notice.wide {
            HStack(spacing: 13) {
                Image(systemName: notice.symbol).font(.system(size: 24, weight: .medium)).foregroundStyle(tint).frame(width: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(notice.title).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Text(notice.value).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white.opacity(0.72)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18).frame(width: width, height: 58).padding(.top, metrics.bar)
        } else {
            HStack(spacing: 0) {
                HStack(spacing: 5) {
                    Image(systemName: notice.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(tint)
                    Text(notice.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                }.frame(width: 90)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Text(notice.value).font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(tint)
                    if let level = notice.level {
                        Circle().stroke(.white.opacity(0.22), lineWidth: 2.6).overlay { Circle().trim(from: 0, to: level).stroke(tint, style: StrokeStyle(lineWidth: 2.6, lineCap: .round)).rotationEffect(.degrees(-90)) }.frame(width: 13, height: 13)
                    }
                }.frame(width: 90)
            }.frame(width: width, height: metrics.bar)
        }
    }
}

struct NoteView: View {
    @ObservedObject var model: IslandModel
    private var empty: Bool { model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 9) {
            HStack {
                Button("Annuler", action: model.cancelNote).foregroundStyle(.white.opacity(0.75)).keyboardShortcut(.cancelAction)
                Spacer()
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                Spacer()
                Button("Garder", action: model.saveNote).foregroundStyle(empty ? .white.opacity(0.5) : model.bright).fontWeight(.semibold)
                    .keyboardShortcut(.return, modifiers: .command).disabled(empty || model.noteState == .saving)
            }
            .buttonStyle(.plain).font(.system(size: 13)).padding(.horizontal, 6)
            TextEditor(text: $model.draft)
                .font(.system(size: 14)).foregroundStyle(.white).tint(model.bright)
                .scrollContentBackground(.hidden).scrollIndicators(.never)
                .padding(.horizontal, 8).padding(.vertical, 9)
                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if model.draft.isEmpty { Text("Écris ta note…").font(.system(size: 14)).foregroundStyle(.white.opacity(0.45)).padding(.leading, 13).padding(.top, 9).allowsHitTesting(false) }
                }
        }
    }
    private var title: String {
        switch model.noteState {
        case .writing: return "Nouvelle note"
        case .saving: return "Enregistrement…"
        case .failed(let why): return why
        }
    }
}
