import Foundation

/// Les endroits du trackpad qui font quelque chose. Les mêmes que sur l'écran.
public enum Zone: String, Codable, Sendable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight, left, right, top, bottom
    public static let corners: [Zone] = [.topLeft, .topRight, .bottomLeft, .bottomRight], edges: [Zone] = [.left, .right, .top, .bottom]
    public var isCorner: Bool { Self.corners.contains(self) }
    /// Un bord qui se parcourt de bas en haut ; les autres, de gauche à droite.
    public var upright: Bool { self == .left || self == .right }
    public var name: String {
        switch self {
        case .topLeft: "En haut à gauche"
        case .topRight: "En haut à droite"
        case .bottomLeft: "En bas à gauche"
        case .bottomRight: "En bas à droite"
        case .left: "Bord gauche"
        case .right: "Bord droit"
        case .top: "Bord du haut"
        case .bottom: "Bord du bas"
        }
    }
}

/// Comment on y fait un geste.
public enum Way: String, Codable, Sendable, CaseIterable {
    case twice, thrice, slide
    public var name: String { switch self { case .twice: "2 touches"; case .thrice: "3 touches"; case .slide: "Glisser" } }
}
/// Un geste à un endroit : ce à quoi on attache une action.
public struct Place: Hashable, Sendable {
    public let zone: Zone, way: Way
    public init(_ zone: Zone, _ way: Way) { self.zone = zone; self.way = way }
    /// Un coin se touche ; un bord se touche ou se longe.
    public static let all: [Place] = Zone.corners.flatMap { [Place($0, .twice), Place($0, .thrice)] } + Zone.edges.flatMap { [Place($0, .slide), Place($0, .twice)] }
    /// Le nom sous lequel il est rangé dans les réglages.
    public var key: String { zone.rawValue + "." + way.rawValue }
    public init?(key: String) {
        let parts = key.split(separator: ".").map(String.init)
        guard parts.count == 2, let zone = Zone(rawValue: parts[0]), let way = Way(rawValue: parts[1]) else { return nil }
        self.init(zone, way)
    }
}

/// Un doigt posé. x va de gauche à droite, y de bas en haut, de 0 à 1.
public struct Finger: Equatable, Sendable {
    public let id: Int32, x, y: Double
    /// Sa largeur en millimètres : une paume est bien plus large.
    public var width: Double
    public init(id: Int32 = 1, x: Double, y: Double, width: Double = 8) { self.id = id; self.x = x; self.y = y; self.width = width }
}

/// Reconnaît deux ou trois touches dans un coin ou au bord, et le glissé le long d'un bord. Aucune horloge ici : l'heure est toujours donnée.
public struct Gestures: Sendable {
    public enum Event: Equatable, Sendable {
        case tap(Zone), triple(Zone)
        /// Un glissé : son départ, puis le chemin parcouru depuis (1 : tout le trackpad), et l'endroit du doigt le long du bord.
        case begin(Zone, at: Double), move(Zone, by: Double, at: Double), end(Zone)
    }
    /// En millimètres et en secondes.
    public static let corner = 15.0, edge = 7.0, start = 4.0, still = 3.0, short = 0.24, between = 0.34, palm = 17.0
    /// Le chemin qui fait passer une barre de 0 à 100 % : un peu moins que tout le bord, pour y arriver d'un seul geste.
    public static let reach = 0.82

    public var width = 122.0, height = 74.0
    /// Ce qui sert à quelque chose ; le reste du trackpad est laissé tranquille.
    public var live: Set<Place> = Set(Place.all)

    private struct Contact { let id: Int32, x, y, since: Double; var alone, dead: Bool, far = 0.0, sliding: Zone? = nil, origin = 0.0 }
    private var contact: Contact?, last: (zone: Zone, at: Double, count: Int)?
    /// Deux touches faites là où trois veulent dire autre chose : on attend de savoir. Le numéro change à chaque attente.
    public private(set) var waiting: Int?
    private var held: Zone?, turn = 0

    public init() {}

    /// Le coin, ou le bord, où se trouve ce point.
    public func corner(x: Double, y: Double) -> Zone? {
        let left = x * width < Self.corner, right = (1 - x) * width < Self.corner, low = y * height < Self.corner, high = (1 - y) * height < Self.corner
        return high ? (left ? .topLeft : right ? .topRight : nil) : low ? (left ? .bottomLeft : right ? .bottomRight : nil) : nil
    }
    public func edges(x: Double, y: Double) -> [Zone] {
        [(Zone.left, x * width), (.right, (1 - x) * width), (.bottom, y * height), (.top, (1 - y) * height)].filter { $0.1 < Self.edge }.map(\.0)
    }

    /// La touche a eu lieu dans un coin, ou contre un bord.
    private func spot(x: Double, y: Double) -> Zone? { corner(x: x, y: y) ?? edges(x: x, y: y).first }

    /// La troisième touche n'est pas venue : c'étaient bien deux touches. À appeler « between » secondes après une attente.
    public mutating func expire(_ turn: Int) -> [Event] {
        guard waiting == turn else { return [] }
        // Un doigt vient de se poser au même endroit : c'est lui qui dira.
        if let c = contact, c.alone, !c.dead, c.sliding == nil, spot(x: c.x, y: c.y) == held { return [] }
        return settle()
    }
    private mutating func settle() -> [Event] {
        defer { held = nil; waiting = nil; last = nil }
        return waiting == nil ? [] : held.map { [.tap($0)] } ?? []
    }

    /// Un clic, une touche du clavier : ce n'était pas un geste.
    public mutating func cancel() -> [Event] {
        last = nil; held = nil; waiting = nil
        let zone = contact?.sliding
        contact?.sliding = nil; contact?.dead = true
        return zone.map { [.end($0)] } ?? []
    }

    public mutating func frame(_ fingers: [Finger], now: Double) -> [Event] {
        guard let finger = fingers.first(where: { $0.id == contact?.id }) ?? fingers.first else { return lift(now) }
        guard var c = contact else {
            contact = Contact(id: finger.id, x: finger.x, y: finger.y, since: now, alone: fingers.count == 1, dead: finger.width > Self.palm)
            return []
        }
        defer { contact = c }
        // Un deuxième doigt, ou la paume : c'est un autre geste, il est à macOS.
        if fingers.count > 1 || finger.id != c.id { c.alone = false }
        if finger.width > Self.palm, c.sliding == nil { c.dead = true }
        guard c.alone, !c.dead else {
            defer { c.sliding = nil }
            return (c.sliding.map { [.end($0)] } ?? []) + settle()
        }
        let dx = (finger.x - c.x) * width, dy = (finger.y - c.y) * height
        c.far = max(c.far, hypot(dx, dy))
        func along(_ zone: Zone) -> Double { zone.upright ? finger.y : finger.x }
        if let zone = c.sliding { return [.move(zone, by: (along(zone) - c.origin) / Self.reach, at: along(zone))] }
        for zone in edges(x: c.x, y: c.y) where live.contains(Place(zone, .slide)) {
            let (with, across) = zone.upright ? (abs(dy), abs(dx)) : (abs(dx), abs(dy))
            if with >= Self.start, across < with * 0.5 {
                let before = settle()
                c.sliding = zone; c.origin = along(zone); last = nil
                return before + [.begin(zone, at: along(zone))]
            }
        }
        // Parti ailleurs : le doigt déplace simplement le pointeur.
        if c.far > Self.start * 2 { c.dead = true; return settle() }
        return []
    }
    private mutating func lift(_ now: Double) -> [Event] {
        guard let c = contact else { return [] }
        contact = nil
        if let zone = c.sliding { return [.end(zone)] }
        guard c.alone, !c.dead, c.far <= Self.still, now - c.since <= Self.short, let zone = spot(x: c.x, y: c.y), live.contains(Place(zone, .twice)) || live.contains(Place(zone, .thrice)) else {
            let before = settle(); last = nil
            return before
        }
        var before: [Event] = [], count = 1
        if let last, last.zone == zone, c.since - last.at <= Self.between { count = last.count + 1 } else { before = settle() }
        let three = live.contains(Place(zone, .thrice))
        if count == 3 { last = nil; held = nil; waiting = nil; return [.triple(zone)] }
        if count == 2, live.contains(Place(zone, .twice)) {
            guard three else { last = nil; return before + [.tap(zone)] }
            turn += 1; waiting = turn; held = zone
        }
        // Sans trois touches possibles, une deuxième sans action repart de zéro.
        last = count == 2 && !three ? nil : (zone, now, count)
        return before
    }
}
