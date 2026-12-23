import Foundation

/// Un minuteur. L'heure est toujours donnée ; il survit à un redémarrage de l'app.
public struct Countdown: Codable, Equatable, Sendable {
    public private(set) var total: Double
    private var end: Double?      // en marche
    private var left: Double      // en pause

    public init(minutes: Double, now: Double) { total = minutes * 60; left = total; end = now + total }

    public var paused: Bool { end == nil }
    public func remaining(at now: Double) -> Double { max(0, end.map { $0 - now } ?? left) }
    public func fraction(at now: Double) -> Double { total > 0 ? min(1, remaining(at: now) / total) : 0 }
    public func finished(at now: Double) -> Bool { end.map { $0 <= now } ?? false }
    /// Le moment de la fin, s'il est en marche.
    public var ends: Double? { end }

    public mutating func toggle(now: Double) {
        if end != nil { left = remaining(at: now); end = nil } else { end = now + left }
    }
    public mutating func add(minutes: Double, now: Double) {
        let new = max(1, remaining(at: now) + minutes * 60)
        total = max(total, new)
        if end != nil { end = now + new } else { left = new }
    }
    /// 24:31, arrondi à la seconde du dessus : il affiche 0:00 seulement à la fin.
    public func text(at now: Double) -> String { clock(remaining(at: now).rounded(.up)) }
    public var label: String { let m = Int((total / 60).rounded()); return m <= 1 ? "1 minute" : "\(m) minutes" }
}
