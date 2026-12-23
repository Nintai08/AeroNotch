import Foundation

/// L'état du Mac à un instant.
public struct Health: Equatable, Sendable {
    public var chip: Double?        // °C, le point le plus chaud
    public var free: Int64?         // place sur le disque
    public var pressure: Int        // mémoire : 1 normal, 2 élevée, 4 critique
    public var percent: Int?
    public var plugged: Bool
    public init(chip: Double? = nil, free: Int64? = nil, pressure: Int = 1, percent: Int? = nil, plugged: Bool = true) {
        self.chip = chip; self.free = free; self.pressure = pressure; self.percent = percent; self.plugged = plugged
    }
}

public enum Trouble: Equatable, Sendable {
    case battery, hot, memory, disk
    /// Une app en arrière-plan qui vide la batterie.
    case hog(String)
    var key: String { switch self { case .battery: "battery"; case .hot: "hot"; case .memory: "memory"; case .disk: "disk"; case .hog(let name): "hog-" + name } }
    /// Pas deux fois la même alerte avant ce temps.
    var rest: Double { switch self { case .battery, .memory: 3600; case .hot: 1800; case .disk: 6 * 3600; case .hog: 86400 } }
}

/// Quand prévenir. Les seuils et les délais sont ceux de Cyril.
public struct Watch: Sendable {
    public static let hotChip = 95.0, lowDisk: Int64 = 10_000_000_000, hogWatts = 1.5, lowBattery = 10
    public private(set) var told: [String: Double]
    private var hot = 0
    public init(told: [String: Double] = [:]) { self.told = told }

    /// Le problème le plus pressant, s'il y en a un à signaler. Un pic de chaleur d'un instant ne compte pas.
    public mutating func next(_ h: Health, now: Double) -> Trouble? {
        hot = (h.chip ?? 0) >= Self.hotChip ? hot + 1 : 0
        var all: [Trouble] = []
        if !h.plugged, let percent = h.percent, percent <= Self.lowBattery { all.append(.battery) }
        if hot >= 2 { all.append(.hot) }
        if h.pressure >= 4 { all.append(.memory) }
        if let free = h.free, free < Self.lowDisk { all.append(.disk) }
        return all.first { due($0, now: now) }
    }
    public func due(_ t: Trouble, now: Double) -> Bool { let last = told[t.key] ?? -.infinity; return last > now || now - last >= t.rest }
    public mutating func tell(_ t: Trouble, now: Double) { told = told.filter { now - $0.value < 86400 }; told[t.key] = now }
}

/// Dans tout ce qu'un Claude a lancé, le programme qui explique presque toute la mémoire, s'il y en a un.
public func culprit(_ parts: [String: UInt64], of total: UInt64) -> (name: String, memory: UInt64)? {
    guard let top = parts.max(by: { $0.value < $1.value }), top.value >= 1_073_741_824, top.value * 2 >= total else { return nil }
    return (top.key, top.value)
}

/// Prévient quand le son reste trop fort dans un casque. macOS ne donne pas les décibels : seul le volume est connu.
public struct Ears: Sendable {
    public static let loud = 0.8, veryLoud = 0.95, calm = 0.6
    private var since: Double?, told = -Double.infinity, lowered = false
    public init() {}

    public mutating func hear(volume: Double, playing: Bool, now: Double) -> Bool {
        if volume < 0.7 { lowered = true }
        guard playing, volume >= Self.loud - 0.001 else { since = nil; return false }
        let begin = since ?? now
        since = begin
        // Un court instant ne compte pas. Ensuite : un rappel au bout de 20 minutes, ou de 5 si on a baissé puis remonté.
        return now - begin >= (volume >= Self.veryLoud ? 4 : 10) && now - told >= (lowered ? 300 : 1200)
    }
    public mutating func tell(now: Double) { told = now; lowered = false }
}
