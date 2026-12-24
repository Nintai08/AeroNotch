import Foundation

/// Les visages de l'encoche.
public enum Face: String, Equatable, Sendable, CaseIterable {
    case idle       // rien : l'encoche seule
    case claude     // des Claude travaillent, et rien d'autre à montrer
    case compact    // pochette à gauche, son ou minuteur à droite
    case announce   // un nouveau morceau commence
    case notice     // chargeur, casque, fin du minuteur…
    case level      // le volume ou la luminosité change
    case message    // une notification
    case drop       // un fichier approche
    case open       // la souris est dessus
    case note       // on écrit une note
}

/// Les pages du panneau ouvert.
public enum Page: String, Equatable, Sendable, CaseIterable {
    case music, files, tools, timer, stopwatch, batteries, memory, focus, shortcuts, claude
    /// Les onglets de gauche. Claude a son bouton à droite, et seulement quand il tourne.
    public static let tabs: [Page] = [.music, .files, .tools]
    /// Ce que contient le petit menu des outils.
    public static let toolbox: [Page] = [.timer, .stopwatch, .batteries, .memory, .focus, .shortcuts]
    /// L'onglet allumé quand cette page est ouverte.
    public var tab: Page { Self.toolbox.contains(self) ? .tools : self }
}

/// Décide quel visage montrer. Aucune horloge ici : l'heure est toujours donnée.
public struct Brain: Sendable {
    public static let announceTime = 4.0, noticeTime = 2.6, messageTime = 5.5, levelTime = 1.5
    /// En pause, l'encoche s'efface. Ce court délai évite un clignotement quand un lecteur change de morceau.
    public static let pauseTime = 1.2
    /// Après ce temps de silence, le même morceau est annoncé de nouveau.
    public static let forgetTime = 600.0

    public var hovering = false { didSet { if hovering { hidden = false } } }
    /// Masquée à la demande, jusqu'à ce que la souris repasse sur l'encoche noire.
    public private(set) var hidden = false
    public mutating func hide() { hovering = false; holding = false; gripping = false; messageUntil = 0; noticeUntil = 0; announceUntil = 0; levelUntil = 0; sliding = false; hidden = true }
    public var writing = false
    /// Un fichier est tenu près de l'encoche.
    public var dropping = false { didSet { if dropping { hidden = false } } }
    /// La souris est sur une notification : elle reste jusqu'à ce qu'on s'en aille.
    public var holding = false
    /// La souris est sur une alerte qui a un bouton : elle reste aussi.
    public var gripping = false
    public mutating func dismissNotice() { noticeUntil = 0; gripping = false }
    /// Un minuteur, un chronomètre ou une concentration tourne.
    public var timing = false
    /// Combien de Claude sont actifs. Le moins important de tous : montré seulement quand il n'y a rien d'autre.
    public var claudes = 0
    /// On regarde une vidéo en plein écran : elle est annoncée, puis l'encoche se fait oublier.
    public var watching = false
    /// Un jeu ou une vidéo occupe tout l'écran, encoche comprise.
    public var covered = false
    public private(set) var track: Track?
    private var announced: String?
    private var announceUntil = 0.0, noticeUntil = 0.0, messageUntil = 0.0, levelUntil = 0.0, lastPlaying = -Double.infinity

    public init() {}

    public mutating func receive(_ new: Track?, now: Double) {
        if track?.playing == true { lastPlaying = now }
        track = new
        guard let new else { announceUntil = 0; return }
        // Certains lecteurs font une micro-pause en changeant de morceau : l'annonce en cours va à son terme.
        guard new.playing else { return }
        if new.key != announced || now - lastPlaying > Self.forgetTime {
            announced = new.key
            announceUntil = max(now, levelUntil) + Self.announceTime
        }
        lastPlaying = now
    }
    public mutating func notify(now: Double, during: Double = noticeTime) { noticeUntil = max(now, levelUntil) + during }

    /// Un court passage au premier plan, puis ce qui était là revient, et retrouve tout le temps qu'il lui restait.
    public mutating func level(now: Double) {
        let end = now + Self.levelTime, more = end - max(now, levelUntil)
        for time in [\Brain.announceUntil, \.noticeUntil, \.messageUntil] where self[keyPath: time] > now { self[keyPath: time] += more }
        levelUntil = end
    }
    /// La barre est tenue à la souris : elle reste tant qu'on ne la lâche pas.
    public var sliding = false
    public func leveling(at now: Double) -> Bool { !hidden && !covered && !writing && !dropping && (sliding || now < levelUntil) }
    public func levelLeft(at now: Double) -> Double { max(0, levelUntil - now) }
    /// Le son et la lumière passent devant tout, même l'encoche ouverte. Masquée ou sous un jeu, elle les laisse à macOS, qui montre alors sa propre bulle.
    public var acceptsLevels: Bool { !writing && !dropping && !covered && !hidden }

    /// On se sert déjà de l'encoche, ou un jeu la couvre : la notification est laissée à macOS.
    public var acceptsMessages: Bool { !hovering && !writing && !dropping && !covered && !hidden && !gripping }
    public mutating func message(now: Double) { messageUntil = max(now, levelUntil) + Self.messageTime }
    public mutating func dismissMessage() { messageUntil = 0; holding = false }

    public func face(at now: Double) -> Face {
        if writing { return .note }
        if covered { return .idle }
        if dropping { return .drop }
        if leveling(at: now) { return .level }
        if hovering { return .open }
        if hidden { return .idle }
        if gripping { return .notice }
        if holding || now < messageUntil { return .message }
        if now < noticeUntil { return .notice }
        let alive = track.map { $0.playing || now - lastPlaying < Self.pauseTime } ?? false
        if alive, now < announceUntil { return .announce }
        if timing || (alive && !watching) { return .compact }
        return claudes > 0 && !watching ? .claude : .idle
    }

    /// Le prochain moment où le visage peut changer tout seul.
    public func nextChange(after now: Double) -> Double? {
        var times = [announceUntil, noticeUntil, messageUntil, levelUntil]
        if let track, !track.playing { times.append(lastPlaying + Self.pauseTime) }
        return times.filter { $0 > now }.min()
    }
}

/// Taille de l'encoche et du verre qui l'entoure.
public struct Metrics: Equatable, Sendable {
    public let notch: Double, bar: Double
    public init(notch: Double, bar: Double) { self.notch = notch; self.bar = bar }

    public struct Box: Equatable, Sendable { public let width, height, radius: Double }
    /// Ce qu'il y a à montrer, et qui change la taille.
    public struct Content: Equatable, Sendable {
        public var music, timer, files, wideNotice: Bool
        /// L'alerte a un bouton : il lui faut de la place.
        public var button = false
        /// Un temps s'affiche à côté de l'encoche.
        public var activity = false
        public var laps = false, focus = false
        /// Combien de Claude tournent.
        public var claudes: Int
        public var page: Page
        public init(music: Bool = false, timer: Bool = false, files: Bool = false, wideNotice: Bool = false, claudes: Int = 0, page: Page = .music) {
            self.claudes = claudes
            self.music = music; self.timer = timer; self.files = files; self.wideNotice = wideNotice; self.page = page
        }
    }
    /// Toutes les pages ont la même largeur : les onglets ne bougent pas sous la souris.
    public static let openWidth = 404.0
    /// Les raccourcis ont beaucoup à montrer : l'encoche s'élargit pour eux.
    public static let wideWidth = 524.0
    /// Une place de plus à droite, pour arrêter un Claude.
    public static let claudeWidth = 474.0
    /// La fenêtre invisible où tout se dessine : la plus grande page, et la place de l'ombre autour.
    public static let canvas = (width: 600.0, height: 380.0)

    public func box(_ face: Face, _ c: Content) -> Box {
        switch face {
        case .idle: return Box(width: notch, height: bar, radius: 10)
        case .claude: return Box(width: notch + 2 * 38, height: bar + 2, radius: 14)
        case .level: return Box(width: notch + 2 * 62, height: bar + 31, radius: 21)
        case .compact: return Box(width: notch + 2 * (c.activity ? 58 : 40), height: bar + 2, radius: 14)
        case .notice: return c.wideNotice ? Box(width: c.button ? 388 : 330, height: bar + 62, radius: 28) : Box(width: notch + 2 * 92, height: bar + 2, radius: 14)
        case .announce: return Box(width: 372, height: bar + 72, radius: 30)
        case .message: return Box(width: 392, height: bar + 84, radius: 32)
        case .drop: return Box(width: Self.openWidth, height: bar + 112, radius: 34)
        case .note: return Box(width: Self.openWidth, height: bar + 158, radius: 34)
        case .open:
            switch c.page {
            case .music: return Box(width: Self.openWidth, height: bar + (c.music ? 172 : 92), radius: 34)
            case .files: return Box(width: Self.openWidth, height: bar + (c.files ? 162 : 96), radius: 34)
            case .timer: return Box(width: Self.openWidth, height: bar + (c.timer ? 96 : 138), radius: 34)
            case .tools: return Box(width: Self.openWidth, height: bar + 86, radius: 34)
            case .stopwatch: return Box(width: Self.openWidth, height: bar + (c.laps ? 122 : 88), radius: 34)
            case .batteries: return Box(width: Self.openWidth, height: bar + 116, radius: 34)
            case .memory: return Box(width: Self.openWidth, height: bar + 128, radius: 34)
            case .focus: return Box(width: Self.openWidth, height: bar + (c.focus ? 96 : 138), radius: 34)
            case .shortcuts: return Box(width: Self.wideWidth, height: bar + 296, radius: 38)
            // Au-delà de quatre, la liste défile.
            case .claude: return Box(width: Self.claudeWidth, height: bar + 58 + 46 * Double(min(4, max(1, c.claudes))) + 12, radius: 34)
            }
        }
    }
}
