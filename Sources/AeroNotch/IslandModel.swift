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
    let claudes = Claudes()
    @Published var claudeCount = 0
    /// La dernière durée choisie sur la règle du minuteur.
    var lastMinutes = 15.0
    @Published var level: Level?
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
    var hide: () -> Void = {}
    /// Le bouton de l'alerte affichée.
    var act: () -> Void = {}
    func show(_ new: Page) { withAnimation(.spring(duration: 0.42, bounce: 0.18)) { page = new } }

    var box: Metrics.Box {
        var content = Metrics.Content(music: track != nil, timer: countdown != nil, files: shelfFull, wideNotice: notice?.wide == true, claudes: claudeCount, page: page)
        content.button = notice?.action != nil || notice?.net != nil || notice?.arrival == .network
        return metrics.box(face, content)
    }
    var messageRGB: RGB { messageColor.map(Palette.deep) ?? RGB(0.13, 0.13, 0.15) }
    var bright: Color { color.map(Palette.bright).map(Color.init) ?? .white }
    var deepRGB: RGB { color.map(Palette.deep) ?? RGB(0.13, 0.13, 0.15) }
}

extension Color { init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) } }
