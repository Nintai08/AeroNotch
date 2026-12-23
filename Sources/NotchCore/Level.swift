import Foundation

/// Les touches du haut du clavier qui nous intéressent.
public enum MediaKey: Int, Sendable {
    case volumeUp = 0, volumeDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7
    public var isVolume: Bool { self == .volumeUp || self == .volumeDown || self == .mute }
    /// Ce que macOS range dans une touche spéciale : laquelle, et si elle descend ou remonte.
    public static func parse(_ data: Int) -> (key: MediaKey, down: Bool)? {
        guard let key = MediaKey(rawValue: (data >> 16) & 0xFFFF) else { return nil }
        return (key, (data >> 8) & 0xFF == 0x0A)
    }
}

/// Un niveau, de 0 à 1, par crans : 16 comme macOS, ou 64 avec ⌥⇧.
public func stepped(_ value: Double, up: Bool, fine: Bool = false) -> Double {
    let count = fine ? 64.0 : 16.0, now = value * count
    // Entre deux crans, on rejoint le suivant ; dessus, on avance d'un entier.
    return min(1, max(0, (up ? (now + 0.02).rounded(.down) + 1 : (now - 0.02).rounded(.up) - 1) / count))
}
