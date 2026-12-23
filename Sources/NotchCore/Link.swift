import Foundation

/// Décide quand une connexion réseau mérite d'être annoncée : un nouveau réseau, ou un vrai retour. Pas une micro-coupure, ni chaque sortie de veille.
public struct Link: Sendable {
    /// Un réseau se reconnaît à son nom quand on a le droit de le lire, sinon à sa box.
    public struct Place: Equatable, Sendable {
        public var name: String?, gateways: Set<String>
        public init(name: String? = nil, gateways: Set<String> = []) { self.name = name; self.gateways = gateways }
        public func same(_ other: Place) -> Bool {
            if let name, let old = other.name { return name == old }
            return !gateways.isDisjoint(with: other.gateways) || (gateways.isEmpty && other.gateways.isEmpty)
        }
    }
    private var started = false, here: Place?, last: Place?, lostAt = -Double.infinity, quietUntil = -Double.infinity
    public init() {}
    public mutating func woke(now: Double) { quietUntil = now + 20 }
    /// nil : déconnecté. Vrai s'il faut l'annoncer.
    public mutating func change(_ place: Place?, now: Double) -> Bool {
        defer { started = true }
        guard let place else { if here != nil { lostAt = now }; here = nil; return false }
        let before = here
        here = place
        defer { last = place }
        guard started else { return false }
        if let before { return !place.same(before) }
        guard let last, place.same(last) else { return true }
        return now - lostAt >= 3 && now >= quietUntil
    }
}

/// Le débit, d'après ce qui est arrivé et quand.
public struct Flow: Sendable {
    private var points: [(time: Double, bytes: Int)] = []
    public init() {}
    public mutating func add(_ bytes: Int, at time: Double) { points.append((time, bytes)) }
    /// En mégabits par seconde. Le démarrage, toujours lent, est ignoré dès qu'on a de quoi.
    public var mbps: Double? {
        guard let first = points.first, let end = points.last, end.time - first.time > 0.08 else { return nil }
        let from = end.time - first.time > 0.6 ? points.last { $0.time <= first.time + 0.3 } ?? first : first
        return Double(end.bytes - from.bytes) * 8 / 1e6 / (end.time - from.time)
    }
}
public func speedText(_ mbps: Double) -> (number: String, unit: String) {
    func short(_ v: Double) -> String { v < 9.95 ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : "\(Int(v.rounded()))" }
    return mbps >= 1000 ? (short(mbps / 1000), "Gb/s") : (short(max(0, mbps)), "Mb/s")
}
public func speedWord(_ mbps: Double) -> String { mbps >= 100 ? "très rapide" : mbps >= 25 ? "rapide" : mbps >= 8 ? "correct" : "lent" }

/// La connexion vient-elle d'un téléphone ?
public enum Share: Sendable, Equatable {
    case none, apple, other
    /// Un iPhone ou un iPad qui partage sa connexion prend toujours l'adresse 172.20.10.1, en Wi-Fi comme en USB. Les autres téléphones se signalent seulement comme connexion limitée.
    public static func of(gateways: Set<String>, expensive: Bool) -> Share {
        if gateways.contains(where: { $0 == "172.20.10.1" || $0.hasPrefix("172.20.10.1:") || $0.hasPrefix("172.20.10.1%") }) { return .apple }
        return expensive ? .other : .none
    }
}
