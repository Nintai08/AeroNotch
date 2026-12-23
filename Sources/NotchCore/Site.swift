import Foundation

/// Le site qui envoie une notification à travers un navigateur.
public struct Site: Equatable, Sendable {
    public let host: String
    public var name: String
    /// Le nom vient de notre liste : inutile de le demander au site.
    public let known: Bool

    private static let browsers: Set<String> = ["google chrome", "chrome", "google chrome beta", "chromium", "microsoft edge", "brave browser", "brave", "arc", "opera", "vivaldi", "firefox", "safari"]
    private static let names = ["snapchat.com": "Snapchat", "geforcenow.com": "GeForce NOW", "whatsapp.com": "WhatsApp", "instagram.com": "Instagram", "discord.com": "Discord", "messenger.com": "Messenger", "facebook.com": "Facebook",
        "x.com": "X", "twitter.com": "X", "tiktok.com": "TikTok", "youtube.com": "YouTube", "twitch.tv": "Twitch", "reddit.com": "Reddit", "telegram.org": "Telegram", "mail.google.com": "Gmail", "calendar.google.com": "Google Agenda",
        "chat.google.com": "Google Chat", "meet.google.com": "Google Meet", "outlook.live.com": "Outlook", "outlook.office.com": "Outlook", "teams.microsoft.com": "Microsoft Teams", "slack.com": "Slack", "github.com": "GitHub", "linkedin.com": "LinkedIn",
        "netflix.com": "Netflix", "spotify.com": "Spotify", "claude.ai": "Claude", "chatgpt.com": "ChatGPT", "ecoledirecte.com": "École Directe", "pinterest.com": "Pinterest", "notion.so": "Notion"]

    /// Chrome écrit l'adresse du site dans le sous-titre. Une app ordinaire peut écrire ce qu'elle veut : seuls les navigateurs comptent.
    public static func find(app: String, subtitle: String, body: String) -> Site? {
        guard browsers.contains(app.lowercased()) else { return nil }
        let lines = [subtitle] + [body.components(separatedBy: "\n").last ?? "", body.components(separatedBy: "\n").first ?? ""]
        return lines.lazy.compactMap(host).first.map(Site.init(host:))
    }
    public init(host: String) {
        self.host = host
        let parts = host.split(separator: ".").map(String.init)
        // Du plus précis au plus large : mail.google.com avant google.com.
        let found = parts.indices.lazy.compactMap { Self.names[parts[$0...].joined(separator: ".")] }.first
        known = found != nil
        // « exemple.co.uk » : le nom est avant les deux derniers morceaux.
        let short = parts.count > 2 && parts[parts.count - 1].count == 2 && ["co", "com", "org", "net", "gouv", "ac"].contains(parts[parts.count - 2])
        let word = parts[max(0, parts.count - (short ? 3 : 2))]
        name = found ?? word.prefix(1).uppercased() + word.dropFirst()
    }
    /// Une adresse publique, et rien d'autre : ni phrase, ni machine du réseau local.
    public static func host(_ text: String) -> String? {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t.hasPrefix("https://") { t = String(t.dropFirst(8)) }
        if t.hasSuffix("/") { t = String(t.dropLast()) }
        guard t.count < 100, t.range(of: #"^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,24}$"#, options: .regularExpression) != nil, !["local", "lan", "home", "internal", "localhost", "arpa"].contains(t.components(separatedBy: ".").last ?? "") else { return nil }
        return t
    }
    /// Le texte sans l'adresse, qui n'apprend rien une fois le nom et le logo affichés.
    public static func clean(_ text: String) -> String {
        text.components(separatedBy: "\n").filter { host($0) == nil }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Les logos annoncés par une page, le meilleur d'abord.
    public static func logos(in html: String, base: URL) -> [URL] {
        var found: [(url: URL, score: Int)] = []
        for tag in tags("link", html) {
            let rel = attribute("rel", tag)?.lowercased() ?? ""
            guard rel.contains("icon"), !rel.contains("mask"), let href = attribute("href", tag), let url = URL(string: href.replacingOccurrences(of: "&amp;", with: "&"), relativeTo: base)?.absoluteURL, url.scheme == "https", url.pathExtension.lowercased() != "svg" else { continue }
            let touch = rel.contains("apple-touch"), size = attribute("sizes", tag).flatMap { Int($0.lowercased().split(separator: "x").first ?? "") } ?? (touch ? 170 : 32)
            // Une icône faite pour l'écran d'accueil a de vrais bords ; au-delà de 512, c'est lourd pour rien.
            found.append((url, min(size, 512) + (touch ? 400 : 0)))
        }
        return found.sorted { $0.score > $1.score }.map(\.url)
    }
    /// Le nom que le site se donne.
    public static func title(in html: String) -> String? {
        let metas = tags("meta", html)
        for wanted in ["apple-mobile-web-app-title", "application-name", "og:site_name"] {
            for tag in metas where (attribute("name", tag) ?? attribute("property", tag))?.lowercased() == wanted {
                if let text = attribute("content", tag)?.replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 24 { return text }
            }
        }
        return nil
    }
    private static func tags(_ name: String, _ html: String) -> [String] { matches("<\(name)\\b[^>]*>", html, 0) }
    private static func attribute(_ name: String, _ tag: String) -> String? { matches("(?<![\\w-])\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", tag, nil).first }
    private static func matches(_ pattern: String, _ text: String, _ group: Int?) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            (group.map { [$0] } ?? Array(1..<m.numberOfRanges)).lazy.compactMap { Range(m.range(at: $0), in: text).map { String(text[$0]) } }.first
        }
    }
}
