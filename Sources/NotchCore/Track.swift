import Foundation

/// Le morceau en cours, tel que l'assistant le décrit.
public struct Track: Equatable, Sendable {
    public var title, artist, app, artKey: String
    public var duration, elapsed, at: Double
    public var playing: Bool
    /// Faux pour un lecteur qui n'annonce rien à macOS : on sait qu'il joue, pas plus.
    public var controllable = true

    public init(title: String, artist: String = "", app: String = "", artKey: String = "", duration: Double = 0, elapsed: Double = 0, at: Double = 0, playing: Bool = true) {
        self.title = title; self.artist = artist; self.app = app; self.artKey = artKey
        self.duration = duration; self.elapsed = elapsed; self.at = at; self.playing = playing
    }

    /// Ce qui distingue un morceau d'un autre.
    public var key: String { title + "\u{1F}" + artist }

    public func position(at now: Double) -> Double {
        let raw = elapsed + (playing ? max(0, now - at) : 0)
        return duration > 0 ? min(max(0, raw), duration) : max(0, raw)
    }

    /// Une ligne de l'assistant. La pochette n'est là que lorsqu'elle change.
    public static func parse(_ line: Data) -> (track: Track?, art: Data?)? {
        guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any], json["error"] == nil else { return nil }
        func number(_ key: String) -> Double { (json[key] as? NSNumber)?.doubleValue ?? 0 }
        func text(_ key: String) -> String { (json[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let title = text("title")
        // Un film sans titre joue quand même : l'app complétera avec le nom de sa fenêtre.
        guard !title.isEmpty || (number("playing") != 0 && !text("app").isEmpty) else { return (nil, nil) }
        // Pendant une pause, macOS annonce un court instant « en lecture » à la vitesse 0.
        let playing = number("playing") != 0 && number("rate") > 0
        let track = Track(title: title, artist: text("artist"), app: text("app"), artKey: text("artKey"),
                          duration: number("duration"), elapsed: number("elapsed"), at: number("at"), playing: playing)
        return (track, (json["art"] as? String).flatMap { Data(base64Encoded: $0) })
    }
}

/// 3:07, 1:02:45
public func clock(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds)
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
