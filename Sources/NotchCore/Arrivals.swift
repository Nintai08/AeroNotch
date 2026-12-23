import Foundation

/// Trie ce qui se branche : un même appareil s'annonce souvent plusieurs fois, et tout se réannonce à la sortie de veille.
public struct Arrivals: Sendable {
    private var seen: [String: Double] = [:]
    private var quietUntil = 0.0
    public init() {}
    public mutating func woke(now: Double) { quietUntil = now + 8 }
    /// Il était là à l'instant : un casque qui change de mode disparaît et revient aussitôt.
    public mutating func present(_ name: String, now: Double) { seen[Self.key(name)] = now }
    public mutating func accept(_ name: String, now: Double) -> Bool {
        let key = Self.key(name)
        defer { seen[key] = now }
        return !key.isEmpty && now >= quietUntil && now - (seen[key] ?? -.infinity) > 5
    }
    /// macOS écrit parfois le même nom avec d'autres espaces ou une autre apostrophe.
    public static func key(_ name: String) -> String {
        name.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }
}

public enum Gadget {
    public enum Way: Sendable { case usb, wireless, audio }
    /// Le dessin qui ressemble le plus à l'appareil, d'après son nom.
    public static func symbol(_ name: String, _ way: Way) -> String {
        let low = name.lowercased()
        func has(_ words: String...) -> Bool { words.contains { low.contains($0) } }
        if has("airpods max") { return "airpods.max" }
        if has("airpods pro") { return "airpods.pro" }
        if has("airpods") { return "airpods" }
        if has("iphone") { return "iphone" }
        if has("ipad") { return "ipad" }
        if has("trackpad") { return "rectangle.and.hand.point.up.left.fill" }
        if has("keyboard", "clavier", "keys") { return "keyboard.fill" }
        if has("mouse", "souris") { return "computermouse.fill" }
        if has("controller", "manette", "dualsense", "dualshock", "xbox", "joy-con", "gamepad") { return "gamecontroller.fill" }
        if has("enceinte", "speaker", "jbl", "soundbar", "homepod") { return "hifispeaker.fill" }
        if way == .audio || has("headset", "headphone", "casque", "buds", "écouteurs") { return "headphones" }
        if has("microphone", "micro ", "yeti") { return "mic.fill" }
        if has("camera", "caméra", "webcam", "cam ") { return "web.camera.fill" }
        if has("printer", "imprimante", "deskjet", "laserjet") { return "printer.fill" }
        if has("lan", "ethernet") { return "network" }
        if has("disk", "ssd", "flash", "storage", "cruzer", "datatraveler", "usb drive", "card reader") { return "externaldrive.fill" }
        return way == .wireless ? "dot.radiowaves.left.and.right" : "cable.connector"
    }

    /// La batterie d'un appareil sans fil, dans la réponse de « system_profiler -json SPBluetoothDataType ». Pour deux écouteurs, le plus vide.
    public static func battery(of name: String, in data: Data) -> Double? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let blocks = json["SPBluetoothDataType"] as? [[String: Any]] else { return nil }
        for device in blocks.flatMap({ $0["device_connected"] as? [[String: Any]] ?? [] }) {
            for (found, value) in device where Arrivals.key(found) == Arrivals.key(name) {
                guard let value = value as? [String: Any] else { continue }
                let levels = ["device_batteryLevelMain", "device_batteryLevelLeft", "device_batteryLevelRight"].compactMap { (value[$0] as? String).flatMap { Double($0.filter(\.isNumber)) } }
                return levels.filter { $0 > 0 && $0 <= 100 }.min().map { $0 / 100 }
            }
        }
        return nil
    }
}

/// « 12 Go libres »
public func freeText(_ bytes: Int64) -> String {
    let giga = Double(bytes) / 1e9
    return giga >= 1000 ? String(format: "%.1f To libres", giga / 1000).replacingOccurrences(of: ".", with: ",") : giga >= 1 ? "\(Int(giga)) Go libres" : "\(Int(Double(max(0, bytes)) / 1e6)) Mo libres"
}
