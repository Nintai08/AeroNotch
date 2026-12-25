import Foundation

/// La fiche que chaque Claude ouvert tient dans ~/.claude/sessions : son nom, ce qu'il fait, depuis quand.
public struct ClaudeSession: Equatable, Sendable {
    public enum State: Int, Sendable { case working, waiting, idle }
    public let pid: Int32
    public let name: String
    public let state: State
    /// Début du travail en cours, ou du repos.
    public let since: Double

    public static func parse(_ data: Data) -> ClaudeSession? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let pid = (json["pid"] as? NSNumber)?.int32Value, pid > 0,
              (json["kind"] as? String ?? "interactive") == "interactive" else { return nil }
        func moment(_ key: String) -> Double { ((json[key] as? NSNumber)?.doubleValue ?? 0) / 1000 }
        let status = (json["status"] as? String ?? "").lowercased()
        // « shell » : il a fini, seule une commande tourne encore derrière lui. Ce n'est pas travailler.
        let state: State = status == "busy" ? .working : status.contains("wait") || status.contains("input") ? .waiting : .idle
        // Pendant le travail, l'état est réécrit souvent : c'est la demande qui compte.
        let changed = max(moment("statusUpdatedAt"), moment("startedAt")), asked = moment("promptedAt")
        var name = (json["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            let folder = json["cwd"] as? String ?? ""
            name = folder.isEmpty || folder == NSHomeDirectory() ? "Claude" : (folder as NSString).lastPathComponent
        }
        return ClaudeSession(pid: pid, name: name, state: state, since: state == .working && asked > 0 ? asked : changed)
    }

    public func text(at now: Double) -> String {
        let time = ago(now - since)
        switch state {
        case .working: return since > 0 ? "travaille depuis " + time : "travaille"
        case .waiting: return "attend ta réponse"
        case .idle: return since > 0 ? "au repos depuis " + time : "au repos"
        }
    }
}

/// « 40 s », « 12 min », « 3 h 05 », « 2 j »
public func ago(_ seconds: Double) -> String {
    let s = Int(max(0, seconds))
    if s < 60 { return "\(s) s" }
    if s < 3600 { return "\(s / 60) min" }
    if s < 86400 { let m = s / 60 % 60; return m == 0 ? "\(s / 3600) h" : String(format: "%d h %02d", s / 3600, m) }
    return "\(s / 86400) j"
}
/// « 412 Mo », « 1,3 Go »
public func memoryText(_ bytes: UInt64) -> String {
    let mega = Double(bytes) / 1_048_576
    return mega < 1000 ? "\(Int(mega.rounded())) Mo" : String(format: "%.1f Go", mega / 1024).replacingOccurrences(of: ".", with: ",")
}
/// « 0,04 W », « 1,3 W »
public func wattText(_ watts: Double) -> String { String(format: watts < 0.095 ? "%.2f W" : "%.1f W", max(0, watts)).replacingOccurrences(of: ".", with: ",") }

/// Un processus et tous ceux qu'il a lancés.
public func family(of root: Int32, parents: [Int32: Int32]) -> Set<Int32> {
    var children: [Int32: [Int32]] = [:]
    for (pid, parent) in parents where pid != parent { children[parent, default: []].append(pid) }
    var found: Set<Int32> = [root], next = [root]
    while let one = next.popLast() { for child in children[one] ?? [] where found.insert(child).inserted { next.append(child) } }
    return found
}
