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

/// Un doigt posé. x va de gauche à droite, y de bas en haut, de 0 à 1.
public struct Finger: Equatable, Sendable {
    public let id: Int32, x, y: Double
    /// Sa largeur en millimètres : une paume est bien plus large.
    public var width: Double
    public init(id: Int32 = 1, x: Double, y: Double, width: Double = 8) { self.id = id; self.x = x; self.y = y; self.width = width }
}

/// Reconnaît la double touche dans un coin et le glissé le long d'un bord. Aucune horloge ici : l'heure est toujours donnée.
public struct Gestures: Sendable {
    public enum Event: Equatable, Sendable {
        case tap(Zone)
        /// Un glissé : son départ, puis le chemin parcouru depuis (1 : tout le trackpad), et l'endroit du doigt le long du bord.
        case begin(Zone, at: Double), move(Zone, by: Double, at: Double), end(Zone)
    }
    /// En millimètres et en secondes.
    public static let corner = 15.0, edge = 7.0, start = 4.0, still = 3.0, short = 0.24, between = 0.34, palm = 17.0
    /// Le chemin qui fait passer une barre de 0 à 100 % : un peu moins que tout le bord, pour y arriver d'un seul geste.
    public static let reach = 0.82

    public var width = 122.0, height = 74.0
    /// Ce qui sert à quelque chose ; le reste du trackpad est laissé tranquille.
    public var live: Set<Zone> = Set(Zone.allCases)

    private struct Contact { let id: Int32, x, y, since: Double; var alone, dead: Bool, far = 0.0, sliding: Zone? = nil, origin = 0.0 }
    private var contact: Contact?, last: (zone: Zone, at: Double)?

    public init() {}

    /// Le coin, ou le bord, où se trouve ce point.
    public func corner(x: Double, y: Double) -> Zone? {
        let left = x * width < Self.corner, right = (1 - x) * width < Self.corner, low = y * height < Self.corner, high = (1 - y) * height < Self.corner
        return high ? (left ? .topLeft : right ? .topRight : nil) : low ? (left ? .bottomLeft : right ? .bottomRight : nil) : nil
    }
    public func edges(x: Double, y: Double) -> [Zone] {
        [(Zone.left, x * width), (.right, (1 - x) * width), (.bottom, y * height), (.top, (1 - y) * height)].filter { $0.1 < Self.edge }.map(\.0)
    }

    /// Un clic, une touche du clavier : ce n'était pas un geste.
    public mutating func cancel() -> [Event] {
        last = nil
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
            return c.sliding.map { [.end($0)] } ?? []
        }
        let dx = (finger.x - c.x) * width, dy = (finger.y - c.y) * height
        c.far = max(c.far, hypot(dx, dy))
        func along(_ zone: Zone) -> Double { zone.upright ? finger.y : finger.x }
        if let zone = c.sliding { return [.move(zone, by: (along(zone) - c.origin) / Self.reach, at: along(zone))] }
        for zone in edges(x: c.x, y: c.y) where live.contains(zone) {
            let (with, across) = zone.upright ? (abs(dy), abs(dx)) : (abs(dx), abs(dy))
            if with >= Self.start, across < with * 0.5 {
                c.sliding = zone; c.origin = along(zone); last = nil
                return [.begin(zone, at: along(zone))]
            }
        }
        // Parti ailleurs : le doigt déplace simplement le pointeur.
        if c.far > Self.start * 2 { c.dead = true }
        return []
    }
    private mutating func lift(_ now: Double) -> [Event] {
        guard let c = contact else { return [] }
        contact = nil
        if let zone = c.sliding { return [.end(zone)] }
        guard c.alone, !c.dead, c.far <= Self.still, now - c.since <= Self.short, let zone = corner(x: c.x, y: c.y), live.contains(zone) else { last = nil; return [] }
        if let last, last.zone == zone, c.since - last.at <= Self.between { self.last = nil; return [.tap(zone)] }
        last = (zone, now)
        return []
    }
}
