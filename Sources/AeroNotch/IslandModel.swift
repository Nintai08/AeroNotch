import ApplicationServices
import SwiftUI
import NotchCore

/// Tout ce que la vue affiche, et les actions de ses boutons.
@MainActor
final class IslandModel: ObservableObject {
    @Published var face: Face = .idle
    @Published var track: Track?
    @Published var cover: NSImage?
    @Published var color: RGB?
    @Published var notice: Notice?
    /// Pour les essais : l'animation de branchement arrêtée à cet instant.
    var frozen: Double?
    @Published var muted: Bool?
    @Published var dark = true
    @Published var draft = ""
    @Published var noteState = NoteState.writing
    @Published var coverRatio: CGFloat = 1
    @Published var page: Page = .music
    @Published var countdown: Countdown?
    @Published var message: Message?
    @Published var messageIcon: NSImage?
    @Published var messageColor: RGB?
    @Published var dropSide: Landing.Side?
    @Published var shelfFull = false
    let shelf = Shelf()
    let pad = PadModel()
    let claudes = Claudes()
    @Published var claudeCount = 0
    @Published var stopwatch: Stopwatch?
    /// La concentration en cours, et les apps dont elle retient les notifications.
    @Published var focus: Countdown?
    @Published var held: [String] = []
    var lastFocus = 25.0
    var canFocus: Bool { AXIsProcessTrusted() }
    let gauges = Gauges()
    /// Ce qui se compte à côté de l'encoche. Un seul à la fois : le minuteur, puis le chronomètre s'il tourne, puis la concentration.
    enum Activity: Equatable {
        case timer(Countdown), stopwatch(Stopwatch), focus(Countdown)
        var page: Page { switch self { case .timer: .timer; case .stopwatch: .stopwatch; case .focus: .focus } }
        var paused: Bool { if case .timer(let t) = self { t.paused } else { false } }
        func text(at now: Double) -> String { switch self { case .timer(let t), .focus(let t): t.text(at: now); case .stopwatch(let s): clock(s.elapsed(at: now)) } }
        func part(at now: Double) -> Double { switch self { case .timer(let t), .focus(let t): t.fraction(at: now); case .stopwatch(let s): s.elapsed(at: now).truncatingRemainder(dividingBy: 60) / 60 } }
    }
    var activity: Activity? { countdown.map { .timer($0) } ?? stopwatch.flatMap { $0.running ? .stopwatch($0) : nil } ?? focus.map { .focus($0) } }
    /// La dernière durée choisie sur la règle du minuteur.
    var lastMinutes = 15.0
    @Published var level: Level?
    /// La barre glissée : la nouvelle valeur, puis nil quand on la lâche.
    var slide: (Double?) -> Void = { _ in }
    @Published var sliding = false
    @Published var metrics = Metrics(notch: 179, bar: 32)

    enum NoteState: Equatable { case writing, saving, failed(String) }

    var toggle: () -> Void = {}, next: () -> Void = {}, previous: () -> Void = {}
    var seek: (Double) -> Void = { _ in }
    var openPlayer: () -> Void = {}
    var writeNote: () -> Void = {}, cancelNote: () -> Void = {}, saveNote: () -> Void = {}
    var capture: () -> Void = {}, toggleMic: () -> Void = {}, toggleDark: () -> Void = {}

    var openMessage: () -> Void = {}
    var startTimer: (Double) -> Void = { _ in }, extendTimer: (Double) -> Void = { _ in }
    var toggleTimer: () -> Void = {}, stopTimer: () -> Void = {}
    var toggleStopwatch: () -> Void = {}, lap: () -> Void = {}, resetStopwatch: () -> Void = {}
    var startFocus: (Double) -> Void = { _ in }, extendFocus: (Double) -> Void = { _ in }, stopFocus: () -> Void = {}
    var hide: () -> Void = {}
    /// Le bouton de l'alerte affichée.
    var act: () -> Void = {}
    func show(_ new: Page) { withAnimation(.spring(duration: 0.42, bounce: 0.18)) { page = new } }

    var box: Metrics.Box { box(face) }
    func box(_ face: Face) -> Metrics.Box {
        var content = Metrics.Content(music: track != nil, timer: countdown != nil, files: shelfFull, wideNotice: notice?.wide == true, claudes: claudeCount, page: page)
        content.activity = activity != nil; content.laps = stopwatch?.marks.isEmpty == false; content.focus = focus != nil
        content.button = notice?.action != nil || notice?.net != nil || notice?.arrival == .network
        return metrics.box(face, content)
    }
    var messageRGB: RGB { messageColor.map(Palette.deep) ?? RGB(0.13, 0.13, 0.15) }
    var bright: Color { color.map(Palette.bright).map(Color.init) ?? .white }
    var deepRGB: RGB { color.map(Palette.deep) ?? RGB(0.13, 0.13, 0.15) }
}

extension Color { init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) } }
