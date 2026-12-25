import AppKit
import Combine
import ServiceManagement
import SwiftUI
import NotchCore

/// La fenêtre de l'encoche, la souris, et ce qui fait changer de visage.
@MainActor
final class Island {
    private final class Panel: NSPanel {
        var typing = false
        override var canBecomeKey: Bool { typing }
        override func constrainFrameRect(_ rect: NSRect, to screen: NSScreen?) -> NSRect { rect }
    }
    private final class Host: NSHostingView<IslandView> {
        var menu_: () -> NSMenu? = { nil }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func menu(for event: NSEvent) -> NSMenu? { menu_() }
        override var safeAreaInsets: NSEdgeInsets { NSEdgeInsets() }
    }

    let model = IslandModel()
    private var brain = Brain()
    private let battery = Battery(), sound = Sound(), devices = Devices(), vitals = Vitals(), wifi = Wifi(), strip = Strip(), banners = Banners()
    private lazy var player = Player(sound: sound)
    private var panel: Panel!
    private var monitors: [Any] = []
    private var dwell: DispatchWorkItem?, wake: DispatchWorkItem?
    private var dwellInside = false
    private var menuShown = false
    /// Essais : une souris simulée remplace la vraie (« --parcours »).
    var pointer: () -> NSPoint = { NSEvent.mouseLocation }
    var onFace: (Face) -> Void = { _ in }
    /// Essais : garde un visage ouvert (« --show open »).
    var forced: Face?

    func start() {
        makePanel()
        place()
        wire()
        player.start(); battery.start(); sound.start(); devices.start(); strip.start(); Recents.shared.start()
        if forced == nil { vitals.start(); levels.start(); startGestures(); wifi.start(ask: Bundle.main.bundlePath.hasPrefix("/Applications/")) }
        // Une version d'essai ne demande pas l'autorisation : c'est l'app installée qui en a besoin.
        if forced == nil || forced == .message { banners.start(ask: Bundle.main.bundlePath.hasPrefix("/Applications/")) }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp]
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in MainActor.assumeIsolated { self?.follow(event.type); self?.mouse() } },
                    NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in MainActor.assumeIsolated { self?.mouse() }; return event }].compactMap { $0 }
        resumeTimer()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.place(); self?.glow.replace() } }
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
        }
        refresh()
    }
    func stop() { player.stop(); Pad.shared.stop(); Pointer.release() }

    // MARK: Fenêtre

    private func makePanel() {
        panel = Panel(contentRect: NSRect(origin: .zero, size: IslandView.canvas), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: 30)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false; panel.acceptsMouseMovedEvents = true; panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.appearance = NSAppearance(named: .darkAqua)
        let host = Host(rootView: IslandView(model: model))
        host.menu_ = { [weak self] in self?.menu() }
        let landing = Landing(frame: NSRect(origin: .zero, size: IslandView.canvas))
        host.frame = landing.bounds; host.autoresizingMask = [.width, .height]
        landing.addSubview(host)
        landing.side = { $0.x > IslandView.canvas.width / 2 + Metrics.openWidth / 2 - 143 ? .airdrop : .keep }
        landing.onHover = { [weak self] side in self?.model.dropSide = side }
        landing.onDrop = { [weak self] urls, side in self?.dropped(urls, side) }
        panel.contentView = landing
    }
    private func place() {
        guard let screen = Screen.notched, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { return panel.orderOut(nil) }
        model.metrics = Metrics(notch: right.minX - left.maxX, bar: screen.safeAreaInsets.top)
        let size = IslandView.canvas
        panel.setFrame(NSRect(x: ((left.maxX + right.minX) / 2 - size.width / 2).rounded(), y: screen.frame.maxY - size.height, width: size.width, height: size.height), display: true)
        Spaces.float(panel)
    }
    /// La place occupée par l'encoche à l'écran.
    private var zone: NSRect { zone(of: model.box) }
    private func zone(of box: Metrics.Box) -> NSRect {
        return NSRect(x: panel.frame.midX - box.width / 2, y: panel.frame.maxY - box.height, width: box.width, height: box.height + 2)
    }

    // MARK: Visage

    private func refresh() {
        guard panel != nil else { return }
        let now = Date().timeIntervalSince1970
        if let screen = Screen.notched { brain.covered = Screen.covered(screen) }
        brain.watching = brain.track?.playing == true && Spaces.isFullScreen(Spaces.current) && Screen.playsVideo()
        banners.accepting = brain.acceptsMessages
        updateGlow()
        let face = forced ?? brain.face(at: now)
        if face != model.face {
            let old = model.face
            if face == .level { parked = old == .open }
            // Une barre passée par-dessus le panneau ouvert le rend tel quel.
            if face == .open { if !(parked && old == .level) { prepareOpen(from: old) }; model.claudes.begin() } else { model.claudes.end() }
            model.face = face
            onFace(face)
            // La barre est partie : si la souris attend toujours là, l'encoche peut s'ouvrir.
            if old == .level, forced == nil { DispatchQueue.main.async { [weak self] in self?.mouse() } }
        }
        panel.ignoresMouseEvents = !(zone.contains(pointer()) && face != .idle)
        wake?.cancel()
        guard let next = brain.nextChange(after: now) else { return }
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        wake = work
        DispatchQueue.main.asyncAfter(deadline: .now() + next - now + 0.02, execute: work)
    }
    private var parked = false
    private func prepareOpen(from old: Face) {
        model.shelf.clean()
        // La page la plus utile : ce que l'encoche montrait, ce qui joue, sinon les fichiers posés, sinon le minuteur.
        if model.page != wanted { model.page = wanted ?? (old == .claude ? .claude : model.track != nil ? .music : !model.shelf.items.isEmpty ? .files : model.activity?.page ?? .music) }
        wanted = nil
        model.dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        sound.muted { [weak self] in self?.model.muted = $0 }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
    private var wanted: Page?
    private func notify(_ notice: Notice, during: Double = Brain.noticeTime) {
        model.notice = notice
        brain.notify(now: Date().timeIntervalSince1970, during: during)
        refresh()
    }

    /// Une station d'accueil branche tout d'un coup : chacun passe à son tour.
    private var line: [Notice] = [], lineBusy = false
    private var alertAction: (id: UUID, run: () -> Void)?
    private func arrive(_ notice: Notice) {
        // Masquée, elle ne garde rien pour plus tard.
        guard !brain.hidden else { return }
        line.append(notice)
        if !lineBusy { nextArrival() }
    }
    private func nextArrival() {
        guard !line.isEmpty else { lineBusy = false; return }
        lineBusy = true
        guard !leveling else { return DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.nextArrival() } }
        let notice = line.removeFirst()
        withAnimation(.spring(duration: 0.4, bounce: 0.18)) { notify(notice, during: notice.kind == .problem ? 9 : notice.net != nil ? 8 : 3.8) }
        DispatchQueue.main.asyncAfter(deadline: .now() + (notice.kind == .problem || notice.net != nil ? 5 : 2.4)) { [weak self] in self?.nextArrival() }
    }
    private func detail(_ id: UUID, _ change: (inout Notice) -> Void, hold: Double? = nil) {
        if let i = line.firstIndex(where: { $0.id == id }) { change(&line[i]) }
        else if var shown = model.notice, shown.id == id {
            change(&shown)
            withAnimation(.easeOut(duration: 0.3)) { model.notice = shown }
            if let hold { brain.notify(now: Date().timeIntervalSince1970, during: hold); refresh() }
        }
    }

    // MARK: Un fichier approche

    private var boardCount = 0, carrying = false
    private func follow(_ type: NSEvent.EventType) {
        let board = NSPasteboard(name: .drag)
        switch type {
        case .leftMouseDown: boardCount = board.changeCount; carrying = false; if !tapClicks { Pad.shared.clicked() }
        case .leftMouseDragged:
            if !carrying, board.changeCount != boardCount, !Handle.Grip.carrying, Landing.holdsFiles(board) { carrying = true }
            if carrying { approach() }
        case .leftMouseUp: carrying = false; if brain.dropping { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.endDrop() } }
        default: break
        }
    }
    private func approach() {
        let point = pointer(), wide: CGFloat = brain.dropping ? 270 : 230, deep: CGFloat = brain.dropping ? 210 : 150
        let near = brain.hidden ? zone.contains(point) : abs(point.x - panel.frame.midX) < wide && point.y > panel.frame.maxY - deep
        guard near != brain.dropping else { return }
        if near { brain.dropping = true; refresh(); watchDrop() } else { endDrop() }
    }
    /// Le lâcher ne s'annonce pas toujours : on vérifie que le bouton est encore tenu.
    private func watchDrop() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.brain.dropping else { return }
            if NSEvent.pressedMouseButtons & 1 == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.endDrop() } } else { self.watchDrop() }
        }
    }
    private func endDrop() {
        guard brain.dropping else { return }
        carrying = false; brain.dropping = false; model.dropSide = nil
        refresh()
    }
    private func dropped(_ urls: [URL], _ side: Landing.Side) {
        model.shelf.add(urls, select: true)
        wanted = .files
        brain.hovering = true
        if brain.dropping { endDrop() } else { refresh() }
        if side == .airdrop { model.shelf.airdrop(urls) }
    }

    private func mouse() {
        let point = pointer(), inside = zone.contains(point)
        strip.mouse(point)
        panel.ignoresMouseEvents = !(inside && model.face != .idle)
        guard !brain.dropping else { return }
        // Ouverte par un geste : elle ne se referme pas avant qu'on soit venu dessus.
        if pinned != nil { if inside { pinned?.cancel(); pinned = nil } else { return } }
        if model.face == .level, forced == nil { return overBar(inside, point) }
        guard inside != (brain.hovering || brain.holding || brain.gripping), !menuShown, forced == nil else { dwell?.cancel(); dwell = nil; return }
        if dwell != nil { if dwellInside == inside { return }; dwell?.cancel() }
        dwellInside = inside
        // Traverser l'encoche pour aller vers un menu ne l'ouvre pas ; en sortir une fraction de seconde ne la ferme pas.
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.dwell = nil
            // Un bouton tenu enfoncé (la barre d'avancement) peut sortir du cadre.
            guard self.zone.contains(pointer()) == inside, NSEvent.pressedMouseButtons == 0 || inside || self.rehearsing else { return self.mouse() }
            if inside, self.model.face == .message { self.brain.holding = true }
            else if inside, self.model.face == .notice, self.model.notice?.action != nil { self.brain.gripping = true }
            else if !inside, self.brain.gripping { self.brain.dismissNotice() }
            else if !inside, self.brain.holding { self.brain.dismissMessage() }
            else { self.brain.hovering = inside }
            self.refresh()
        }
        dwell = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (inside ? 0.12 : 0.28), execute: work)
    }

    private var leveling: Bool { brain.leveling(at: Date().timeIntervalSince1970) }
    /// La souris près de la barre de son ou de lumière : elle peut la glisser. L'encoche attend que la barre s'en aille pour s'ouvrir.
    private func overBar(_ inside: Bool, _ point: NSPoint) {
        dwell?.cancel(); dwell = nil
        if brain.hovering, !zone(of: model.box(.open)).contains(point) { brain.hovering = false; parked = false }
        // Chaque mouvement dessus lui redonne du temps.
        let now = Date().timeIntervalSince1970
        if inside, brain.levelLeft(at: now) < Brain.levelTime - 0.25 { brain.level(now: now); refresh() }
    }
    private var hold: Timer?
    private func slide(_ value: Double?) {
        guard let level = model.level else { return }
        brain.sliding = value != nil; model.sliding = value != nil
        if let value {
            levels.slide(level, to: value)
            // Tenue sans bouger, elle reste, et ce qui attend derrière ne perd rien.
            if hold == nil { hold = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { guard let self else { return }; self.brain.level(now: Date().timeIntervalSince1970); if NSEvent.pressedMouseButtons == 0, !self.rehearsing { self.slide(nil) } } } }
        } else {
            hold?.invalidate(); hold = nil
            brain.level(now: Date().timeIntervalSince1970); refresh()
        }
    }

    // MARK: Actions

    private func wire() {
        strip.overIsland = { [weak self] in guard let self else { return false }; return self.zone.contains(pointer()) }
        player.onChange = { [weak self] track, cover in
            guard let self, !self.staged else { return }
            withAnimation(.spring(duration: 0.45, bounce: 0.15)) {
                self.model.track = track
                self.model.cover = cover?.image
                self.model.color = cover?.color
                self.model.coverRatio = min(1.78, max(1, cover?.ratio ?? 1))
            }
            self.brain.receive(track, now: Date().timeIntervalSince1970)
            self.refresh()
        }
        model.shelf.$items.map { !$0.isEmpty }.removeDuplicates().sink { [weak self] full in withAnimation(.spring(duration: 0.4, bounce: 0.18)) { self?.model.shelfFull = full } }.store(in: &links)
        model.claudes.$windows.map(\.count).removeDuplicates().dropFirst().sink { [weak self] count in
            guard let self else { return }
            self.model.claudeCount = count
            if count == 0, self.model.page == .claude { self.model.show(.music) }
        }.store(in: &links)
        model.claudes.$active.map(\.count).removeDuplicates().sink { [weak self] count in
            guard let self else { return }
            self.brain.claudes = count
            self.refresh()
        }.store(in: &links)
        // Le bon nombre est connu avant même d'ouvrir le panneau.
        model.claudes.$opened.removeDuplicates().dropFirst().sink { [weak self] count in if self?.model.face != .open { self?.model.claudeCount = count } }.store(in: &links)
        model.claudes.watch()
        model.hide = { [weak self] in
            guard let self else { return }
            self.dwell?.cancel(); self.dwell = nil
            self.brain.hide()
            self.refresh()
        }
        banners.onMessage = { [weak self] in self?.received($0) }
        model.openMessage = { [weak self] in
            guard let self, let message = self.model.message else { return }
            self.banners.open(message)
            self.brain.dismissMessage(); self.dwell?.cancel(); self.dwell = nil
            self.refresh()
        }
        model.startTimer = { [weak self] minutes in self?.remember(minutes); self?.setTimer(Countdown(minutes: minutes, now: Date().timeIntervalSince1970)) }
        model.extendTimer = { [weak self] in self?.change { $0.add(minutes: $1, now: $2) }($0) }
        model.toggleTimer = { [weak self] in self?.change { timer, _, now in timer.toggle(now: now) }(0) }
        model.toggleStopwatch = { [weak self] in
            let now = Date().timeIntervalSince1970
            if self?.model.stopwatch == nil { self?.setStopwatch(Stopwatch(now: now)) } else { self?.model.stopwatch.map { var s = $0; s.toggle(now: now); self?.setStopwatch(s) } }
        }
        model.lap = { [weak self] in self?.model.stopwatch.map { var s = $0; s.lap(now: Date().timeIntervalSince1970); self?.setStopwatch(s) } }
        model.resetStopwatch = { [weak self] in self?.setStopwatch(nil) }
        model.startFocus = { [weak self] minutes in
            guard let self else { return }
            self.model.lastFocus = minutes; self.model.held = []
            if self.keeping { UserDefaults.standard.set(minutes, forKey: "dureeConcentration") }
            self.setFocus(Countdown(minutes: minutes, now: Date().timeIntervalSince1970))
        }
        model.extendFocus = { [weak self] minutes in self?.model.focus.map { var f = $0; f.add(minutes: minutes, now: Date().timeIntervalSince1970); self?.setFocus(f) } }
        model.stopFocus = { [weak self] in self?.endFocus(rang: false) }
        model.stopTimer = { [weak self] in self?.setTimer(nil) }
        battery.onNotice = { [weak self] notice in
            guard let self else { return }
            // Entre 6 et 10 %, l'alerte de performance s'en charge, en plus visible.
            guard notice.arrival != nil else { if Vitals.on, let level = notice.level, level > 0.055, level < 0.105 { return }; return self.notify(notice) }
            self.arrive(notice)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if let watts = Battery.watts { self.detail(notice.id) { $0.value = "Chargeur \(watts) W" } } }
        }
        sound.onDevices = { [weak self] in self?.devices.audio($0) }
        levels.free = { [weak self] in self?.brain.acceptsLevels == true && self?.panel.isVisible == true && Screen.notched != nil }
        levels.onLevel = { [weak self] level in
            guard let self else { return }
            self.model.level = level
            self.brain.level(now: Date().timeIntervalSince1970)
            self.refresh()
        }
        model.slide = { [weak self] in self?.slide($0) }
        if let minutes = UserDefaults.standard.object(forKey: "dureeConcentration") as? Double { model.lastFocus = min(180, max(1, minutes)) }
        if let minutes = UserDefaults.standard.object(forKey: "dureeMinuteur") as? Double { model.lastMinutes = min(180, max(1, minutes)) }
        wifi.free = { [weak self] in guard let self else { return false }; return !self.brain.hidden && !self.brain.covered }
        wifi.onArrival = { [weak self] notice, act in self?.alertAction = (notice.id, act); self?.arrive(notice) }
        wifi.onDetail = { [weak self] in self?.detail($0, $2, hold: $1) }
        sound.onMic = { [weak self] muted in
            guard let self, !self.staged else { return }
            withAnimation(.easeOut(duration: 0.2)) { self.model.muted = muted }
            self.updateGlow()
        }
        levels.track = { [weak self] in self?.model.track }
        levels.seek = { [player] in player.seek($0) }
        model.claudes.onShow = { [weak self] in self?.pinned?.cancel(); self?.pinned = nil; self?.close() }
        sound.onOutput = { [weak self] in self?.devices.wireless($0, .audio) }
        vitals.free = { [weak self] in guard let self else { return false }; return self.brain.acceptsMessages && !self.brain.watching && !self.lineBusy }
        vitals.playing = { [weak self] in self?.model.track?.playing == true ? self?.model.track?.app : nil }
        vitals.showClaude = { [weak self] in guard let self else { return }; self.wanted = .claude; self.brain.hovering = true; self.refresh(); self.model.show(.claude) }
        vitals.headphones = { [sound] in sound.headphones($0) }
        vitals.lower = { [sound] in sound.lower(to: $0) }
        vitals.onAlert = { [weak self] notice, act in self?.alertAction = (notice.id, act); self?.arrive(notice) }
        model.act = { [weak self] in
            guard let self, let action = self.alertAction, action.id == self.model.notice?.id else { return }
            self.alertAction = nil
            self.brain.dismissNotice(); self.refresh()
            action.run()
        }
        devices.onArrival = { [weak self] in self?.arrive($0) }
        devices.onDetail = { [weak self] in self?.detail($0, $1) }
        model.toggle = { [player] in player.send(.toggle) }
        model.next = { [player] in player.send(.next) }
        model.previous = { [player] in player.send(.previous) }
        model.seek = { [player] in player.seek($0) }
        model.openPlayer = { [weak self] in
            guard let id = self?.model.track?.app, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
        model.capture = { [weak self] in
            self?.close()
            // La barre de capture de macOS (comme ⇧⌘5) : aucune autorisation à donner.
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.screenshot.launcher") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
        }
        model.toggleMic = { [weak self] in
            guard let self, let muted = self.model.muted else { return }
            self.sound.setMuted(!muted) { [weak self] in self?.model.muted = $0 }
        }
        model.toggleDark = { [weak self] in
            guard let self else { return }
            self.model.dark.toggle()
            Spaces.setDark(self.model.dark)
        }
        model.writeNote = { [weak self] in
            guard let self else { return }
            self.model.noteState = .writing
            self.brain.writing = true
            self.panel.typing = true
            self.refresh()
            self.panel.makeKey()
            self.focusNote(tries: 12)
        }
        model.cancelNote = { [weak self] in self?.endNote() }
        model.saveNote = { [weak self] in self?.saveNote() }
    }
    private lazy var levels = Levels(sound: sound)

    // MARK: Les gestes du trackpad

    let halo = Halo()
    private var moving: (zone: Zone, level: Level, base: Double, notch: Bool)?, unlit: DispatchWorkItem?
    /// « Toucher pour cliquer » est allumé : un clic suit chaque touche, il ne dit plus rien.
    private let tapClicks = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"].contains { CFPreferencesCopyAppValue("Clicking" as CFString, $0 as CFString) as? Bool == true }

    private func startGestures() {
        let pad = Pad.shared
        pad.onEvent = { [weak self] in self?.gesture($0) }
        pad.onFinger = { [weak self] in self?.model.pad.finger = $0 }
        model.pad.onChange = { [weak self] in self?.listenGestures() }
        listenGestures()
        // Après une veille, macOS n'envoie plus rien tant qu'on ne redemande pas.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { MainActor.assumeIsolated { pad.check(force: true) } } }
        }
        let look = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in MainActor.assumeIsolated { pad.check() } }
        look.tolerance = 10
    }
    private func listenGestures() { Pad.shared.listen(Pad.on ? model.pad.live : []) }

    func gesture(_ event: Gestures.Event) {
        switch event {
        case .tap(let zone), .triple(let zone):
            var place = Place(zone, .twice)
            if case .triple = event { place = Place(zone, .thrice) }
            let act = model.pad.act(place)
            guard act != .none, levels.dry || !Screen.gaming() else { return }
            light(place)
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            halo.show(act, in: zone)
            if !levels.dry { perform(act, zone) }
        case .begin(let zone, let at):
            // Un bouton tenu enfoncé : on sélectionne ou on déplace quelque chose.
            guard levels.dry || (NSEvent.pressedMouseButtons == 0 && !Screen.gaming()), let kind = model.pad.act(Place(zone, .slide)).kind, let level = levels.now(kind) else { return }
            light(Place(zone, .slide), stay: true)
            if !levels.dry { Pointer.hold() }
            // En haut, la barre de l'encoche est déjà au bon endroit.
            let notch = zone == .top && levels.free() && Screen.notched.map { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } == true
            moving = (zone, level, level.value, notch)
            show(level, at)
        case .move(let zone, let by, let at):
            guard var m = moving, m.zone == zone else { return }
            Pointer.keep()
            let wanted = m.base + by, value = min(1, max(0, wanted))
            // Au bout, repartir dans l'autre sens agit tout de suite.
            m.base += value - wanted
            let old = m.level.value
            if value != old { m.level = levels.apply(m.level, value) }
            if Int(old * 16) != Int(value * 16) { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
            moving = m
            show(m.level, at)
        case .end:
            guard moving != nil else { return }
            moving = nil
            Pointer.release(); halo.release(); light(nil)
        }
    }
    private func show(_ level: Level, _ at: Double) {
        guard let m = moving else { return }
        halo.model.bare = m.notch
        halo.show(level, at: at, in: m.zone)
        if m.notch { levels.onLevel(level) }
    }
    /// L'endroit s'allume aussi sur la page des raccourcis, qui passe à ses réglages.
    private func light(_ place: Place?, stay: Bool = false) {
        unlit?.cancel()
        if let place { model.pad.lit = place.zone; if model.face == .open, model.page == .shortcuts { withAnimation(.spring(duration: 0.3, bounce: 0.25)) { model.pad.look(at: place) } } }
        guard !stay else { return }
        let work = DispatchWorkItem { [weak self] in self?.model.pad.lit = nil }
        unlit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }
    private func perform(_ act: Act, _ zone: Zone) {
        func later(_ run: @escaping @MainActor () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { MainActor.assumeIsolated(run) } }
        /// Ce qui vient d'être fait, quand le nom de l'action ne le dit pas.
        func say(_ name: String, _ symbol: String? = nil, _ color: RGB? = nil) { halo.show(act, name: name, symbol: symbol, color: color, in: zone) }
        func turned(_ now: Bool?, _ on: String, _ off: String, _ symbols: (String, String)? = nil) { say(now == nil ? "Impossible sur ce Mac" : now! ? on : off, now == nil ? "exclamationmark.triangle.fill" : symbols.map { now! ? $0.0 : $0.1 }) }
        func key(_ id: Int, _ code: Int, _ flags: CGEventFlags) { if !Run.hotkey(id, code: code, flags: flags) { say("Éteint dans Réglages › Clavier", "keyboard.badge.ellipsis") } }
        if let id = act.shortcut { return Run.start("/usr/bin/shortcuts", ["run", id]) }
        if let path = act.app { return FileManager.default.fileExists(atPath: path) ? Run.open(path) : say("App introuvable", "questionmark.app") }
        // Taper une touche ou ranger une fenêtre passe par l'Accessibilité.
        let needs: Set<String> = ["spotlight", "gauche", "droite", "haut", "bas", "agrandir", "centrer", "pleinecran", "bureaugauche", "bureaudroite", "reduire", "fermer", "notifications", "controle", "toutecran", "zone", "copiezone", "textezone"]
        if needs.contains(act.id) || act.group == .edit, !AXIsProcessTrusted() { return say("Accessibilité à autoriser", "hand.raised.fill") }
        let tiles: [String: Tile] = ["gauche": .left, "droite": .right, "haut": .top, "bas": .bottom, "agrandir": .full, "centrer": .center]
        if let tile = tiles[act.id] {
            switch Windows.place(tile) { case nil: say("Aucune fenêtre", "macwindow"); case false?: say("Remise à sa place", "arrow.uturn.backward"); default: break }
            return
        }
        let front = NSWorkspace.shared.frontmostApplication
        switch act.id {
        // Fenêtres
        case "mission": Run.dock("expose.awake")
        case "fenetres": Run.dock("expose.front.awake")
        case "bureau": Run.dock("showdesktop.awake")
        case "apps": Run.open("/System/Applications/Apps.app")
        case "spotlight": key(64, 49, .maskCommand)
        case "precedente":
            guard let app = Recents.shared.previous, let url = app.bundleURL else { return say("Aucune autre app") }
            say(app.localizedName ?? act.name); Run.open(url.path)
        case "pleinecran": if Windows.fullScreen() == nil { say("Pas de plein écran ici") }
        case "bureaugauche": key(79, 123, .maskControl)
        case "bureaudroite": key(81, 124, .maskControl)
        case "reduire": if !Windows.minimize() { say("Aucune fenêtre", "macwindow") }
        case "masquerapp": front?.hide()
        case "masquerautres": for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app != front && !app.isHidden { app.hide() }
        case "fermer": if !Windows.close() { say("Aucune fenêtre", "macwindow") }
        case "quitter":
            guard let front, front.bundleIdentifier != "com.apple.finder" else { return say("Le Finder reste ouvert") }
            say("Quitter " + (front.localizedName ?? "l’app")); front.terminate()
        // Son et musique
        case "aimer":
            guard let track = model.track else { return say("Rien en lecture", "music.note") }
            Like.press(track.app) { answer in
                switch answer {
                case .liked: say("Dans tes favoris")
                case .unliked: say("Retiré des favoris", "heart.slash.fill")
                case .sent: break
                case .refused: say("Accès à autoriser", "hand.raised.fill")
                case .unknown: say("Pas de j’aime dans ce lecteur", "heart.slash.fill")
                }
            }
        case "lecture": say(model.track?.playing == true ? "Pause" : "Lecture", model.track?.playing == true ? "pause.fill" : "play.fill"); model.toggle()
        case "suivant": model.next()
        case "precedent": model.previous()
        case "reculer", "avancer":
            guard let track = model.track, track.controllable else { return say("Rien en lecture", "music.note") }
            let to = max(0, track.position(at: Date().timeIntervalSince1970) + (act.id == "avancer" ? 10 : -10))
            model.seek(track.duration > 0 ? min(track.duration - 1, to) : to)
        case "lecteur": if model.track == nil { say("Rien en lecture", "music.note") } else { model.openPlayer() }
        case "muet": sound.press(.mute, fine: false) { v in let off = v.muted || v.value < 0.001; say(off ? "Son coupé" : "Son remis", off ? "speaker.slash.fill" : "speaker.wave.3.fill") }
        case "micro": sound.muted { [weak self] muted in
            guard let muted else { return say("Ce micro ne se coupe pas", "mic.fill") }
            self?.sound.setMuted(!muted) { [weak self] now in self?.model.muted = now; say(now == true ? "Micro coupé" : "Micro ouvert", now == true ? "mic.slash.fill" : "mic.fill", now == true ? nil : RGB(0.50, 0.90, 0.72)) }
        }
        case "sortie": sound.nextOutput { name in say(name ?? "Une seule sortie", name.map { Gadget.symbol($0, .audio) }) }
        // Mac
        case "sombre":
            let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) != .darkAqua
            say(dark ? "Mode sombre" : "Mode clair", dark ? "moon.fill" : "sun.max.fill"); model.dark = dark; Spaces.setDark(dark)
        case "nightshift": turned(Switches.nightShift(), "Night Shift allumé", "Night Shift éteint", ("sunset.fill", "sun.max.fill"))
        case "truetone": turned(Switches.trueTone(), "True Tone allumé", "True Tone éteint")
        case "veille": turned(Switches.stayAwake(), "L’écran reste allumé", "Veille normale", ("cup.and.saucer.fill", "moon.zzz.fill"))
        case "economiseur": later { Run.open("/System/Library/CoreServices/ScreenSaverEngine.app") }
        // Le temps de voir l'effet.
        case "ecran": later { Run.start("/usr/bin/pmset", ["displaysleepnow"]) }
        case "verrouiller": later { Run.lock() }
        case "suspendre": later { Run.start("/usr/bin/pmset", ["sleepnow"]) }
        case "wifi": turned(Switches.wifi(), "Wi-Fi allumé", "Wi-Fi éteint", ("wifi", "wifi.slash"))
        case "bluetooth": if !Switches.bluetoothAllowed { say("Bluetooth à autoriser", "hand.raised.fill") } else { turned(Switches.bluetooth(), "Bluetooth allumé", "Bluetooth éteint") }
        case "notifications": if !Windows.pressExtra("com.apple.menuextra.clock") { say("Introuvable") }
        case "controle": if !Windows.pressExtra("com.apple.menuextra.controlcenter") { say("Introuvable") }
        case "reglages": Run.open("/System/Applications/System Settings.app")
        // Captures et fichiers
        case "capture": model.capture()
        // Le temps que l'effet s'en aille de l'image.
        case "toutecran": DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { key(28, 20, [.maskCommand, .maskShift]) }
        case "zone": key(30, 21, [.maskCommand, .maskShift])
        case "copiezone": key(31, 21, [.maskCommand, .maskControl, .maskShift])
        case "textezone": if !Clip.text({ found in say(found ? "Texte copié" : "Aucun texte trouvé", found ? "checkmark.circle.fill" : "text.viewfinder") }) { say("Éteint dans Réglages › Clavier", "keyboard.badge.ellipsis") }
        case "pipette": Clip.color { name, color in say("\(name) copiée", "circle.fill", color) }
        case "airdrop": Run.open("/System/Library/CoreServices/Finder.app/Contents/Applications/AirDrop.app")
        case "telechargements": if let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first { NSWorkspace.shared.open(folder) }
        case "corbeille": NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"))
        // Édition
        case "copier": Run.command("c")
        case "coller": Run.command("v")
        case "collerbrut": if Clip.plain() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { Run.command("v") } } else { say("Pas de texte à coller") }
        case "annuler": Run.command("z")
        case "retablir": Run.command("z", shift: true)
        case "tout": Run.command("a")
        case "chercher": Run.command("f")
        case "emojis": Run.press(49, [.maskCommand, .maskControl])
        case "actualiser": Run.command("r")
        case "onglet": Run.command("t")
        case "rouvrir": Run.command("t", shift: true)
        case "ongletsuivant": Run.press(48, .maskControl)
        case "ongletprecedent": Run.press(48, [.maskControl, .maskShift])
        // Encoche
        case "note": model.writeNote()
        case "minuteur":
            if let timer = model.countdown { say(timer.paused ? "Minuteur repris" : "Minuteur en pause", timer.paused ? "play.fill" : "pause.fill"); model.toggleTimer() }
            else { say("Minuteur \(Countdown(minutes: model.lastMinutes, now: 0).label)"); model.startTimer(model.lastMinutes) }
        case "chrono": say(model.stopwatch?.running == true ? "Chrono en pause" : model.stopwatch == nil ? "Chrono lancé" : "Chrono repris"); model.toggleStopwatch()
        case "concentration":
            say(model.focus == nil ? "Concentration" : "Concentration finie")
            if model.focus == nil { model.startFocus(model.lastFocus) } else { model.stopFocus() }
        case "ouvrir": peek(nil)
        case "fichiers": peek(.files)
        case "batteries": peek(.batteries)
        case "memoire": peek(.memory)
        case "claude": if model.claudes.opened > 0 { peek(.claude) } else { say("Aucun Claude ouvert") }
        case "masquer": pinned = nil; model.hide()
        default: break
        }
    }

    /// Ouverte par un geste, alors que la souris est ailleurs : elle attend un peu qu'on vienne, puis se referme. Le même geste la referme aussi.
    private var pinned: DispatchWorkItem?
    private func peek(_ page: Page?) {
        if pinned != nil, model.face == .open, page == nil || model.page == page { pinned?.cancel(); pinned = nil; return close() }
        pinned?.cancel()
        let end = DispatchWorkItem { [weak self] in guard let self else { return }; self.pinned = nil; if !self.zone.contains(self.pointer()) { self.close() } }
        pinned = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: end)
        wanted = page
        brain.hovering = true; refresh()
        if let page { model.show(page) }
    }

    // MARK: Micro coupé

    let glow = Glow()
    /// La lueur rouge suit le micro. Jamais sur un jeu ; sur une vidéo en plein écran, seulement si une app écoute le micro.
    private func updateGlow() {
        guard forced == nil, !rehearsing else { return }
        guard model.muted == true, Glow.on else { return glow.set(false) }
        guard brain.covered else { return glow.set(true) }
        guard !Screen.gaming() else { return glow.set(false) }
        sound.micUsed { [weak self] used in guard let self, self.brain.covered else { return }; self.glow.set(used && self.model.muted == true && Glow.on) }
    }
    private var links: Set<AnyCancellable> = []

    private var messages = Turns<Message>(), turn: DispatchWorkItem?
    private func received(_ message: Message) {
        // Concentration : on note seulement de quelle app elle vient. macOS la garde dans son Centre de notifications.
        if model.focus != nil { withAnimation(.spring(duration: 0.3)) { model.held.append(message.from) }; return }
        messages.add(message, now: Date().timeIntervalSince1970)
        passMessages()
    }
    /// Montre la suivante dès que la précédente a eu son temps et que personne ne se sert de l'encoche.
    private func passMessages() {
        turn?.cancel(); turn = nil
        // Masquée ou sous un jeu, elle ne garde rien pour plus tard.
        if brain.hidden || brain.covered { messages.clear() }
        if let message = messages.next(now: Date().timeIntervalSince1970, free: brain.acceptsMessages && !brain.holding && !leveling) { show(message) }
        guard !messages.isEmpty else { return }
        let work = DispatchWorkItem { [weak self] in self?.passMessages() }
        turn = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }
    private func show(_ message: Message) {
        var message = message, icon = Apps.icon(Apps.url(named: message.from))
        // Un site : l'app du même nom si elle est là, sinon son logo. Une app fabriquée par le navigateur a une icône grisée : elle ne sert qu'en attendant.
        if let site = message.site, icon == nil || Apps.url(named: message.from)?.path.contains(" Apps.localized/") == true {
            if let logo = Logos.saved(site) {
                icon = logo.image
                if !site.known, let name = logo.name { message.site?.name = name }
            } else {
                Task { [weak self] in if await Logos.ask(site) != nil, self?.model.message?.id == message.id { self?.dress(message) } }
            }
        }
        dress(message, icon)
        brain.message(now: Date().timeIntervalSince1970)
        refresh()
    }
    /// Le logo d'un site nouveau arrive un instant après sa première notification.
    private func dress(_ message: Message) {
        guard let site = message.site, let logo = Logos.saved(site) else { return }
        var message = message
        if !site.known, let name = logo.name { message.site?.name = name }
        dress(message, logo.image)
    }
    private func dress(_ message: Message, _ icon: NSImage?) {
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) {
            model.message = message
            model.messageIcon = icon
            // Une app de l'iPhone absente du Mac n'a pas d'icône : elle garde une teinte à elle.
            model.messageColor = icon.flatMap(Player.color(of:)) ?? (message.from.isEmpty ? nil : RGB(h: hue(of: message.from), s: 0.55, b: 0.85))
        }
    }

    // MARK: Minuteur

    private var alarm: DispatchSourceTimer?
    /// Le dernier minuteur est gardé : l'app peut redémarrer sans le perdre.
    private func resumeTimer() {
        let now = Date().timeIntervalSince1970
        func saved<T: Decodable>(_ key: String, _ type: T.Type) -> T? { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) } }
        if forced == nil {
            if let watch = saved("chronometre", Stopwatch.self) { setStopwatch(watch) }
            if let focus = saved("concentration", Countdown.self) { setFocus(focus.finished(at: now) ? nil : focus) }
        }
        guard forced == nil, let data = UserDefaults.standard.data(forKey: "minuteur"), let timer = try? JSONDecoder().decode(Countdown.self, from: data) else { return }
        setTimer(timer.finished(at: Date().timeIntervalSince1970) ? nil : timer)
    }
    private func change(_ action: @escaping (inout Countdown, Double, Double) -> Void) -> (Double) -> Void {
        { [weak self] minutes in
            guard let self, var timer = self.model.countdown else { return }
            action(&timer, minutes, Date().timeIntervalSince1970)
            self.setTimer(timer)
        }
    }
    private func remember(_ minutes: Double) {
        model.lastMinutes = minutes
        if forced == nil, !rehearsing { UserDefaults.standard.set(minutes, forKey: "dureeMinuteur") }
    }
    private func setTimer(_ timer: Countdown?) {
        alarm?.cancel(); alarm = nil
        withAnimation(.spring(duration: 0.42, bounce: 0.18)) { model.countdown = timer }
        brain.timing = model.activity != nil
        if forced == nil { UserDefaults.standard.set(timer.flatMap { try? JSONEncoder().encode($0) }, forKey: "minuteur") }
        refresh()
        guard let timer, let end = timer.ends else { return }
        // Une minuterie ordinaire peut sonner jusqu'à une minute en retard : macOS regroupe les réveils. Celle-ci est stricte.
        let work = Strict.timer(at: .now() + max(0, end - Date().timeIntervalSince1970)) { [weak self] in
            guard let self else { return }
            self.setTimer(nil)
            self.ring(3)
            self.notify(Notice(kind: .timer, symbol: "timer", title: "Minuteur terminé", value: timer.label), during: 10)
        }
        alarm = work
    }
    /// Vrai si l'on peut écrire dans les réglages : ni essai, ni visage forcé.
    private var keeping: Bool { forced == nil && !rehearsing }
    private func setStopwatch(_ watch: Stopwatch?) {
        withAnimation(.spring(duration: 0.38, bounce: 0.18)) { model.stopwatch = watch }
        brain.timing = model.activity != nil
        if keeping { UserDefaults.standard.set(watch.flatMap { try? JSONEncoder().encode($0) }, forKey: "chronometre") }
        refresh()
    }

    private var focusEnd: DispatchSourceTimer?
    private func setFocus(_ focus: Countdown?) {
        focusEnd?.cancel(); focusEnd = nil
        withAnimation(.spring(duration: 0.42, bounce: 0.18)) { model.focus = focus }
        banners.quiet = focus != nil
        brain.timing = model.activity != nil
        if keeping { UserDefaults.standard.set(focus.flatMap { try? JSONEncoder().encode($0) }, forKey: "concentration") }
        refresh()
        guard let end = focus?.ends else { return }
        focusEnd = Strict.timer(at: .now() + max(0, end - Date().timeIntervalSince1970)) { [weak self] in self?.endFocus(rang: true) }
    }
    /// À la fin, on dit ce qui a attendu.
    private func endFocus(rang: Bool) {
        guard model.focus != nil else { return }
        let held = model.held
        setFocus(nil); model.held = []
        if rang { ring(1) }
        if rang || !held.isEmpty { notify(Notice(kind: .timer, symbol: Page.focus.symbol, title: "Concentration terminée", value: heldText(held)), during: 8) }
    }
    private func ring(_ times: Int) {
        guard times > 0 else { return }
        NSSound(named: "Glass")?.play()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in self?.ring(times - 1) }
    }

    private func close() { dwell?.cancel(); dwell = nil; brain.hovering = false; refresh() }
    /// Le champ n'existe qu'une fois le visage dessiné : on y met le curseur dès qu'il apparaît.
    private func focusNote(tries: Int) {
        func field(_ view: NSView) -> NSTextView? { (view as? NSTextView) ?? view.subviews.lazy.compactMap(field).first }
        guard brain.writing, tries > 0 else { return }
        if let text = panel.contentView.flatMap(field) { panel.makeFirstResponder(text) }
        else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in self?.focusNote(tries: tries - 1) } }
    }
    private func endNote() {
        dwell?.cancel(); dwell = nil
        model.draft = ""
        brain.writing = false
        panel.typing = false
        panel.resignKey()
        Spaces.float(panel)
        brain.hovering = zone.contains(pointer())
        refresh()
    }
    private func saveNote() {
        model.noteState = .saving
        Notes.save(model.draft) { [weak self] problem in
            guard let self else { return }
            // En cas d'échec, le texte reste là.
            if let problem { self.model.noteState = .failed(problem) } else { self.endNote() }
        }
    }

    // MARK: Menu (clic droit sur l'encoche ouverte)

    private func menu() -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ on: Bool? = nil, _ action: @escaping () -> Void) {
            let item = ActionItem(title: title, action: action)
            item.state = on == true ? .on : .off
            menu.addItem(item)
        }
        if Banners.on || Levels.on, !AXIsProcessTrusted() {
            add("Autoriser les notifications, le son et la luminosité…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
        } else {
            add("Notifications dans l’encoche", Banners.on) { Banners.on.toggle() }
            if Banners.on { add("Garder aussi la bannière de macOS", Banners.keepOriginal) { Banners.keepOriginal.toggle() } }
        }
        if wifi.canAskName { add("Afficher le nom du Wi-Fi…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!) } }
        add("Claude actifs quand rien d’autre ne s’affiche", Claudes.idle) { [model] in Claudes.idle.toggle(); model.claudes.look() }
        add("Son et luminosité dans l’encoche", Levels.on) { Levels.on.toggle() }
        add("Raccourcis du trackpad", Pad.on) { [weak self] in Pad.on.toggle(); self?.listenGestures() }
        add("Lueur rouge quand le micro est coupé", Glow.on) { [weak self] in Glow.on.toggle(); self?.updateGlow() }
        add("Alertes de performance", Vitals.on) { Vitals.on.toggle() }
        if Switches.awake { add("Garder l’écran allumé", true) { Switches.stayAwake() } }
        menu.addItem(.separator())
        add("Fond d’écran autour de l’encoche en plein écran", strip.enabled) { [strip] in strip.enabled.toggle() }
        let login = SMAppService.mainApp
        add("Ouvrir au démarrage du Mac", login.status == .enabled) { try? login.status == .enabled ? login.unregister() : login.register() }
        menu.addItem(.separator())
        add("Quitter Aero Notch") { NSApp.terminate(nil) }
        menuShown = true
        menu.delegate = closer
        return menu
    }
    private lazy var closer = MenuCloser { [weak self] in self?.menuShown = false; self?.mouse() }

    // MARK: Essais

    func demo(_ notice: Notice, frozen: Double? = nil) { model.notice = notice; model.frozen = frozen }
    func demo(network share: Share) { wifi.connected(.wifi, share: share) }
    func demo(arrivals: [Notice]) { arrivals.forEach(arrive) }
    func demo(page: Page, files: [URL], minutes: Double?) {
        model.shelf.add(files); model.page = page; wanted = page
        if let minutes { setTimer(Countdown(minutes: minutes, now: Date().timeIntervalSince1970)) }
    }
    /// Des outils en marche et des appareils inventés, pour les photos.
    func demo(stopwatch: Double?, laps: Bool, focus: Double?, held: [String], cells: [Cell]?) {
        let now = Date().timeIntervalSince1970
        if let stopwatch { var s = Stopwatch(now: now - stopwatch); if laps { s.lap(now: now - stopwatch * 0.6); s.lap(now: now - stopwatch * 0.25) }; model.stopwatch = s }
        if let focus { model.focus = Countdown(minutes: focus, now: now - focus * 20); model.held = held }
        model.gauges.fake = cells; brain.timing = model.activity != nil
    }
    /// Un morceau et des Claude inventés : les photos ne montrent rien de vrai.
    private var staged = false
    func stage() {
        staged = true
        let now = Date().timeIntervalSince1970
        model.track = Track(title: "Dernières lueurs", artist: "Les Rivages", duration: 214, elapsed: 83, at: now)
        model.cover = NSImage(size: NSSize(width: 300, height: 300), flipped: false) { frame in
            NSGradient(colors: [NSColor(srgbRed: 0.99, green: 0.66, blue: 0.36, alpha: 1), NSColor(srgbRed: 0.93, green: 0.36, blue: 0.47, alpha: 1), NSColor(srgbRed: 0.33, green: 0.18, blue: 0.46, alpha: 1)])?.draw(in: frame, angle: 90)
            NSColor(srgbRed: 1, green: 0.90, blue: 0.70, alpha: 1).setFill(); NSBezierPath(ovalIn: NSRect(x: 95, y: 92, width: 110, height: 110)).fill()
            for (i, tone) in [0.30, 0.20, 0.12].enumerated() {
                let hill = NSBezierPath(), top = CGFloat(118 - i * 36)
                hill.move(to: .zero); hill.line(to: NSPoint(x: 0, y: top))
                hill.curve(to: NSPoint(x: 300, y: top - 12), controlPoint1: NSPoint(x: 90, y: top + (i == 1 ? -46 : 44)), controlPoint2: NSPoint(x: 200, y: top + (i == 1 ? 50 : -48)))
                hill.line(to: NSPoint(x: 300, y: 0)); hill.close()
                NSColor(srgbRed: tone * 1.5, green: tone * 0.6, blue: tone * 1.6, alpha: 1).setFill(); hill.fill()
            }
            return true
        }
        model.color = RGB(0.90, 0.38, 0.45)
        let list: [(String, String, Double, UInt64, Double, String?)] = [("Refonte du site", "busy", 260, 1_240, 1.8, nil), ("Moteur du jeu", "busy", 1_500, 3_310, 4.6, "Unity"), ("Notes de version", "waiting", 40, 412, 0.05, nil)]
        model.claudes.pretend(list.enumerated().compactMap { i, one in
            let json = #"{"pid":\#(900_001 + i),"name":"\#(one.0)","status":"\#(one.1)","statusUpdatedAt":\#(Int((now - one.2) * 1000))}"#
            return ClaudeSession.parse(Data(json.utf8)).map { Claudes.Window(session: $0, memory: one.3 * 1_048_576, watts: one.4, tty: "", heavy: one.5) }
        })
    }
    func demo(_ message: Message) { received(message) }
    func demo(level: Level) { model.level = level }
    func demoClaudes() { if forced == .open { model.claudes.begin() } }
    private var rehearsal: [DispatchSourceTimer] = [], rehearsing = false
    /// Traverse vite l'encoche (rien ne doit s'ouvrir), s'y pose, ressort un instant, puis s'en va.
    /// from : saute ce qui vient avant cet instant (« --parcours 29.7 » : les barres seulement).
    func rehearse(from: Double = 0) {
        // La vraie souris, le vrai volume et les vraies mesures ne s'en mêlent pas.
        rehearsing = true
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        setFocus(nil); setStopwatch(nil)
        vitals.stop()
        levels.dry = true; sound.onVolume = { _ in }
        let begin = Date(), middle = NSPoint(x: panel.frame.midX, y: panel.frame.maxY - 10), away = NSPoint(x: panel.frame.midX, y: panel.frame.maxY - 500)
        func say(_ text: String) { print(String(format: "%5.2f s  %@", Date().timeIntervalSince(begin), text)); fflush(stdout) }
        onFace = { [weak self] in say("visage : \($0.rawValue), clics \(self?.panel.ignoresMouseEvents == true ? "traversent" : "reçus")") }
        pointer = { away }
        if from == 0 { for (time, place, text) in [(1.0, middle, "passe sur l’encoche"), (1.06, away, "déjà partie"), (2.0, middle, "se pose sur l’encoche"), (3.4, away, "sort un instant"), (3.5, middle, "revient"), (4.4, away, "s’en va")] {
            DispatchQueue.main.asyncAfter(deadline: .now() + time) { [weak self] in say(text); self?.pointer = { place }; self?.mouse() }
        } }
        // Un clic interne sur « Note », annulé aussitôt : la vraie souris ne bouge pas.
        if from == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.model.track != nil else { return say("pas de musique : clic non essayé") }
            let box = self.model.box, spot = NSPoint(x: self.panel.frame.width / 2 - box.width / 2 + 34, y: self.panel.frame.height - box.height + 38)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(with: type, location: spot, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: self.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { self.panel.sendEvent(event) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { say("clavier pour la note : \(self.panel.isKeyWindow ? "oui" : "non"), curseur : \(self.panel.firstResponder is NSTextView ? "oui" : "non")"); self.model.cancelNote() }
        } }
        // Un fichier tenu près de l'encoche, puis lâché dessus. Le presse-papiers de glisser est rempli par nous.
        if from == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 6.2) { [weak self] in
            guard let self else { return }
            let board = NSPasteboard(name: .drag), file = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")
            Shelf.saving = false
            self.follow(.leftMouseDown); board.clearContents(); board.writeObjects([file as NSURL])
            say("un fichier approche"); self.pointer = { NSPoint(x: middle.x + 120, y: middle.y - 90) }
            self.follow(.leftMouseDragged)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                say("lâché"); self.pointer = { middle }; self.dropped([file], .keep)
                say("page \(self.model.page.rawValue), \(self.model.shelf.items.count) fichier, formats : \(self.model.shelf.formats.prefix(4).map(\.label).joined(separator: ", "))")
                self.pointer = { away }; self.mouse()
            }
        } }
        // La règle : un vrai glissé de 105 points vers la gauche (dix minutes de plus), puis « Démarrer ». Le vrai minuteur est rendu ensuite.
        let saved = UserDefaults.standard.data(forKey: "minuteur")
        func send(_ type: NSEvent.EventType, _ x: CGFloat, _ fromTop: CGFloat) {
            let spot = NSPoint(x: panel.frame.width / 2 + x, y: panel.frame.height - fromTop)
            if let event = NSEvent.mouseEvent(with: type, location: spot, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { panel.sendEvent(event) }
        }
        func at(_ time: Double, _ run: @escaping @MainActor () -> Void) { if time >= from { rehearsal.append(Strict.timer(at: .now() + time - from + (from > 0 ? 1 : 0), run)) } }
        at(7.4) { [self] in setTimer(nil); pointer = { middle }; mouse() }
        // De vrais clics dans la fenêtre : l'onglet des outils, puis sa première icône.
        at(7.65) { [self] in model.lastMinutes = 15; send(.leftMouseDown, -108, 16); send(.leftMouseUp, -108, 16) }
        at(8.0) { [self] in say("onglet des outils : page \(model.page.rawValue)"); send(.leftMouseDown, -162, 58); send(.leftMouseUp, -162, 58) }
        at(8.3) { [self] in say("première icône : page \(model.page.rawValue)") }
        at(8.4) { send(.leftMouseDown, 60, 70) }
        for step in 1...21 { at(8.4 + Double(step) * 0.02) { send(.leftMouseDragged, 60 - CGFloat(step) * 5, 70) } }
        for step in 1...5 { at(8.84 + Double(step) * 0.05) { send(.leftMouseDragged, -45, 70) } }
        at(9.15) { send(.leftMouseUp, -45, 70) }
        at(9.8) { send(.leftMouseDown, -131, 136); send(.leftMouseUp, -131, 136) }
        at(10.0) { [self] in
            say("règle glissée de 15 à 25, minuteur : \(model.countdown?.label ?? "aucun")")
            setTimer(nil); UserDefaults.standard.set(saved, forKey: "minuteur")
            say("clic sur masquer"); send(.leftMouseDown, 174, 17); send(.leftMouseUp, 174, 17)
        }
        at(10.3) { [self] in say("masquée : \(brain.hidden ? "oui" : "non"), visage \(model.face.rawValue)"); pointer = { NSPoint(x: middle.x + 125, y: middle.y) }; mouse(); arrive(Notice.samples["casque"]!) }
        at(10.9) { [self] in say("à côté de l'encoche, avec un casque qui arrive : \(model.face.rawValue)"); pointer = { middle }; mouse() }
        at(11.4) { [self] in say("sur l'encoche noire : \(model.face.rawValue)") }
        // Une fausse mémoire saturée : la cause est mesurée pour de vrai, mais le bouton est remplacé par un bouton sans effet.
        at(11.6) { [self] in pointer = { away }; mouse() }
        at(12.6) { [self] in Vitals.saving = false; say("mémoire saturée (faux)"); vitals.judge(Health(pressure: 4)) }
        at(17.6) { [self] in
            say("alerte : \(model.notice.map { "\($0.title), \($0.value), bouton \($0.action ?? "aucun")" } ?? "rien")")
            if let id = alertAction?.id { alertAction = (id, { say("bouton de l'alerte reçu") }) }
            pointer = { middle }; mouse()
        }
        at(18.1) { [self] in say("souris dessus : \(model.face.rawValue)"); send(.leftMouseDown, 145, 61); send(.leftMouseUp, 145, 61); pointer = { away }; mouse() }
        // Un faux volume trop fort, tenu 10 secondes d'un coup. Le bouton n'est pas touché : il baisserait le vrai son.
        at(18.6) { [self] in vitals.listen((0.9, true)) }
        // Trois notifications presque ensemble : chacune doit se voir.
        at(19.2) { [self] in for (i, text) in ["un", "deux", "trois"].enumerated() { received(Message(id: "essai\(i)", app: "Essai", title: "Essai", subtitle: "", body: text)) } }
        for t in [19.6, 22.7, 25.8] { at(t) { [self] in say("rafale : \(model.message?.body ?? "rien"), visage \(model.face.rawValue)") } }
        // La concentration retient les notifications, puis dit combien.
        at(27.0) { [self] in model.startFocus(25); received(Message(id: "tenue", app: "Essai", title: "Essai", subtitle: "", body: "retenue")); model.toggleStopwatch() }
        at(27.6) { [self] in
            say("concentration : \(model.focus?.label ?? "aucune"), \(model.held.count) retenue, affichée : \(model.message?.body == "retenue" ? "OUI" : "non"), activité \(model.activity?.page.rawValue ?? "aucune")")
            model.lap(); model.toggleStopwatch(); say("chronomètre : \(model.stopwatch.map { "\(hundredths($0.elapsed(at: 0)).main + hundredths($0.elapsed(at: 0)).small), \($0.laps.count) tour" } ?? "aucun")"); model.resetStopwatch()
            // Il ne reste qu'un dixième de seconde : elle doit finir toute seule.
            setFocus(Countdown(minutes: 25, now: Date().timeIntervalSince1970 - 1499.9))
        }
        at(27.9) { [self] in say("à l'heure dite : concentration \(model.focus == nil ? "terminée" : "BLOQUÉE"), \(model.notice?.title ?? "rien"), \(model.notice?.value ?? "")") }
        at(29.0) { [self] in vitals.listen((0.9, true)); say("son à 90 % : \(model.notice?.title ?? "rien"), visage \(model.face.rawValue)") }
        // De vraies touches, fabriquées, envoyées à macOS : si l'encoche les prend bien, ni le son ni la lumière ne bougent.
        func key(_ key: MediaKey) {
            for state in [0x0A, 0x0B] {
                NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)), timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: key.rawValue << 16 | state << 8, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
            }
        }
        var before: (Double?, Double?) = (Sound.volume()?.value, Light.value)
        at(29.8) { [self] in before = (Sound.volume()?.value, Light.value); say("touches écoutées : \(levels.tapped ? "oui" : "non")"); if levels.tapped { key(.volumeUp) } }
        at(30.2) { [self] in say("volume + : \(model.level.map { "\($0.kind) \(Int($0.value * 100)) %" } ?? "rien"), visage \(model.face.rawValue)"); if levels.tapped { key(.brightnessDown) } }
        at(30.6) { [self] in
            say("luminosité - : \(model.level.map { "\($0.kind) \(Int($0.value * 100)) %" } ?? "rien"), visage \(model.face.rawValue)")
            say("vrai son \(before.0 == Sound.volume()?.value ? "inchangé" : "CHANGÉ"), vraie lumière \(abs((before.1 ?? 0) - (Light.value ?? 0)) < 0.03 ? "inchangée" : "CHANGÉE")")
        }
        at(32.4) { [self] in say("ensuite : \(model.face.rawValue)") }
        // La barre se glisse à la souris sans ouvrir l'encoche, qui attend qu'elle s'en aille.
        at(32.6) { [self] in _ = levels.press(.volumeUp, down: true, fine: false); pointer = { NSPoint(x: middle.x - 60, y: middle.y - 36) }; mouse() }
        at(32.9) { send(.leftMouseDown, -80, 45) }
        for step in 1...20 { at(32.9 + Double(step) * 0.02) { send(.leftMouseDragged, -80 + CGFloat(step) * 6, 45) } }
        at(33.4) { [self] in say("barre glissée : \(model.level.map { "\(Int($0.value * 100)) %" } ?? "rien"), visage \(model.face.rawValue), tenue \(model.sliding ? "oui" : "NON")") }
        at(35.4) { [self] in say("tenue deux secondes de plus : \(model.face.rawValue)"); send(.leftMouseUp, 40, 45) }
        at(36.6) { [self] in say("lâchée, souris dessus : \(model.face.rawValue)") }
        at(37.6) { [self] in say("barre partie, souris toujours là : \(model.face.rawValue)"); model.show(.memory) }
        at(38.0) { [self] in _ = levels.press(.volumeDown, down: true, fine: false) }
        at(38.3) { [self] in say("touche de volume, encoche ouverte : \(model.face.rawValue)") }
        at(40.0) { [self] in say("ensuite, la même page : \(model.face.rawValue) \(model.page.rawValue)"); pointer = { away }; mouse() }
        at(41.0) { [self] in say("souris partie : \(model.face.rawValue), vrai son \(before.0 == Sound.volume()?.value ? "inchangé" : "CHANGÉ")") }
        // De faux gestes du trackpad : rien n'est réglé ni lancé pour de vrai.
        var keys: Double?
        at(41.2) { [self] in model.pad.saving = false; keys = Keys.value; gesture(.begin(.right, at: 0.3)) }
        for step in 1...30 { at(41.2 + Double(step) * 0.016) { [self] in gesture(.move(.right, by: Double(step) * 0.02, at: 0.3 + Double(step) * 0.016)) } }
        at(41.8) { [self] in say("bord droit : \(halo.model.shown ? "visible" : "RIEN"), \(halo.model.level.map { "\($0.kind) \(Int(($0.value * 100).rounded())) %" } ?? "rien"), encoche \(model.face.rawValue)"); gesture(.move(.right, by: 0.5, at: 0.7)) }
        at(41.9) { [self] in say("au bout, puis un peu en arrière : \(halo.model.level.map { "\(Int(($0.value * 100).rounded())) %" } ?? "rien")"); gesture(.end(.right)) }
        at(43.4) { [self] in say("doigt levé : \(halo.model.shown ? "ENCORE LÀ" : "parti")"); gesture(.begin(.top, at: 0.4)); gesture(.move(.top, by: 0.2, at: 0.6)) }
        at(43.7) { [self] in say("bord du haut : \(halo.model.level.map { "\($0.kind)" } ?? "rien"), encoche \(model.face.rawValue), verre \(halo.model.bare ? "laissé à l'encoche" : "EN DOUBLE")"); gesture(.end(.top)) }
        at(45.4) { [self] in gesture(.tap(.topLeft)) }
        at(45.7) { [self] in say("coin : \(halo.model.shown ? halo.model.name : "RIEN")") }
        at(47.4) { [self] in say("ensuite : \(halo.model.shown ? "ENCORE LÀ" : "parti"), clavier \(abs((keys ?? 0) - (Keys.value ?? 0)) < 0.02 ? "inchangé" : "CHANGÉ"), vrai son \(before.0 == Sound.volume()?.value ? "inchangé" : "CHANGÉ")") }
        at(47.5) { [self] in say("fin, clics \(panel.ignoresMouseEvents ? "traversent" : "reçus")"); NSApp.terminate(nil) }
    }
}

private final class MenuCloser: NSObject, NSMenuDelegate {
    let done: () -> Void
    init(_ done: @escaping () -> Void) { self.done = done }
    func menuDidClose(_ menu: NSMenu) { done() }
}
private final class ActionItem: NSMenuItem {
    private let run: () -> Void
    init(title: String, action: @escaping () -> Void) { run = action; super.init(title: title, action: #selector(fire), keyEquivalent: ""); target = self }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { run() }
}

/// Range la note dans l'app Notes d'Apple.
enum Notes {
    static func save(_ text: String, _ done: @escaping @MainActor (String?) -> Void) {
        let safe = text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        let body = safe.components(separatedBy: "\n").map { "<div>" + ($0.isEmpty ? "<br>" : $0) + "</div>" }.joined()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "on run argv\nwith timeout of 60 seconds\ntell application id \"com.apple.Notes\" to make new note with properties {body:(item 1 of argv)}\nend timeout\nend run", body]
        process.standardOutput = FileHandle.nullDevice
        let errors = Pipe()
        process.standardError = errors
        process.terminationHandler = { ended in
            let text = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let problem = ended.terminationStatus == 0 ? nil : text.contains("-1743") ? "Autorise Notes dans Réglages" : "Notes n’a pas répondu"
            DispatchQueue.main.async { MainActor.assumeIsolated { done(problem) } }
        }
        do { try process.run() } catch { DispatchQueue.main.async { MainActor.assumeIsolated { done("Notes n’a pas répondu") } } }
    }
}

/// Une minuterie qui tombe à l'heure, à l'horloge murale : elle compte aussi pendant la veille.
enum Strict {
    static func timer(at time: DispatchWallTime, _ run: @escaping @MainActor () -> Void) -> DispatchSourceTimer {
        let source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        source.schedule(wallDeadline: time, leeway: .milliseconds(30))
        source.setEventHandler { MainActor.assumeIsolated(run) }
        source.resume()
        return source
    }
}
