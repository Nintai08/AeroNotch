import Foundation

/// Un chronomètre. Comme le minuteur, il survit à un redémarrage de l'app.
public struct Stopwatch: Codable, Equatable, Sendable {
    private var started: Double?, held = 0.0
    /// Le temps total au moment de chaque tour.
    public private(set) var marks: [Double] = []
    public init(now: Double) { started = now }
    public var running: Bool { started != nil }
    public func elapsed(at now: Double) -> Double { held + (started.map { max(0, now - $0) } ?? 0) }
    public mutating func toggle(now: Double) {
        if started != nil { held = elapsed(at: now); started = nil } else { started = now }
    }
    public mutating func lap(now: Double) { if running { marks.append(elapsed(at: now)) } }
    /// La durée de chaque tour fini, du plus récent au plus ancien.
    public var laps: [(number: Int, time: Double)] { marks.indices.reversed().map { ($0 + 1, marks[$0] - ($0 > 0 ? marks[$0 - 1] : 0)) } }
}
/// « 1:04,27 », en deux morceaux : les centièmes s'écrivent plus petit.
public func hundredths(_ seconds: Double) -> (main: String, small: String) {
    let all = Int((max(0, seconds) * 100 + 0.0001).rounded(.down))
    return (clock(Double(all / 100)), String(format: ",%02d", all % 100))
}

/// La batterie d'un appareil.
public struct Cell: Equatable, Sendable, Identifiable {
    public var id: String { name }
    public let name, symbol: String
    public let level: Int           // 0…100
    public var charging = false
    /// Écouteurs et boîtier, quand macOS les distingue.
    public var parts: [Part] = []
    public struct Part: Equatable, Sendable {
        public let name: String, level: Int
        public init(name: String, level: Int) { self.name = name; self.level = level }
    }
    public init(name: String, symbol: String, level: Int, charging: Bool = false, parts: [Part] = []) { self.name = name; self.symbol = symbol; self.level = level; self.charging = charging; self.parts = parts }

    /// Les sources d'énergie de macOS : le Mac d'abord, puis ses accessoires.
    public static func read(_ sources: [[String: Any]]) -> [Cell] {
        var mac: [Cell] = [], others: [Cell] = []
        for s in sources {
            guard let level = percent(s) else { continue }
            let charging = s["Is Charging"] as? Bool ?? ((s["Is Charging"] as? Int) == 1)
            if s["Type"] as? String == "InternalBattery" { mac.append(Cell(name: "MacBook", symbol: "laptopcomputer", level: level, charging: charging)); continue }
            guard s["Type"] as? String == "Accessory Source", let raw = s["Name"] as? String else { continue }
            let kind = s["Accessory Category"] as? String ?? ""
            let parts = (s["Combined Parts"] as? [[String: Any]] ?? []).compactMap { p -> Part? in
                guard let level = percent(p), let side = p["Part Identifier"] as? String else { return nil }
                return Part(name: side == "Left" ? "G" : side == "Right" ? "D" : side == "Case" ? "Boîtier" : side, level: level)
            }
            // Ce qui compte, c'est l'écouteur le plus vide, pas le boîtier.
            let worn = parts.filter { $0.name == "G" || $0.name == "D" }.map(\.level).min()
            others.append(Cell(name: tidy(raw), symbol: symbol(raw, kind), level: worn ?? level, charging: charging, parts: parts))
        }
        return mac + others
    }
    /// Les souris et claviers d'autres marques, que seule la liste Bluetooth connaît.
    public static func read(bluetooth data: Data) -> [Cell] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let blocks = json["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        return blocks.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }.flatMap { $0 }.compactMap { name, value in
            guard let value = value as? [String: Any], let level = Gadget.battery(of: name, in: data) else { return nil }
            return Cell(name: tidy(name), symbol: symbol(name, value["device_minorType"] as? String ?? ""), level: Int((level * 100).rounded()))
        }.sorted { $0.name < $1.name }
    }
    public static func merge(_ first: [Cell], _ more: [Cell]) -> [Cell] {
        first + more.filter { new in !first.contains { Arrivals.key($0.name) == Arrivals.key(new.name) } }
    }
    private static func percent(_ s: [String: Any]) -> Int? {
        guard let now = s["Current Capacity"] as? Int, let full = s["Max Capacity"] as? Int, full > 0, s["Is Present"] as? Bool != false else { return nil }
        return min(100, max(0, Int((Double(now) / Double(full) * 100).rounded())))
    }
    /// « AirPods Pro #2 - Find My » → « AirPods Pro »
    public static func tidy(_ name: String) -> String {
        let short = name.replacingOccurrences(of: " - Find My", with: "").replacingOccurrences(of: #"\s#\d+$"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? name : short
    }
    private static func symbol(_ name: String, _ kind: String) -> String {
        let known = Gadget.symbol(name, .wireless)
        guard known == "dot.radiowaves.left.and.right" else { return known }
        let low = kind.lowercased()
        return low.contains("mouse") ? "computermouse.fill" : low.contains("keyboard") ? "keyboard.fill" : low.contains("trackpad") ? "rectangle.and.hand.point.up.left.fill" : low.contains("head") ? "headphones" : low.contains("speaker") ? "hifispeaker.fill" : low.contains("game") ? "gamecontroller.fill" : low.contains("phone") ? "iphone" : known
    }
}

/// La mémoire vive, comme la compte le Moniteur d'activité.
public struct Memory: Equatable, Sendable {
    public let used, total: UInt64
    public let pressure: Int        // 1 normale, 2 élevée, 4 critique
    public init(used: UInt64, total: UInt64, pressure: Int) { self.used = used; self.total = total; self.pressure = pressure }
    public var part: Double { total > 0 ? min(1, Double(used) / Double(total)) : 0 }
    public var word: String { pressure >= 4 ? "Saturée" : pressure >= 2 ? "Bien remplie" : "Tout va bien" }
}

/// Ce que la concentration a retenu : « 3 notifications : WhatsApp, Discord ».
public func heldText(_ apps: [String]) -> String {
    guard !apps.isEmpty else { return "Aucune notification" }
    var names: [String] = []
    for app in apps where !app.isEmpty && !names.contains(app) { names.append(app) }
    let count = apps.count == 1 ? "1 notification" : "\(apps.count) notifications"
    return names.isEmpty ? count : count + " : " + names.prefix(3).joined(separator: ", ") + (names.count > 3 ? "…" : "")
}
