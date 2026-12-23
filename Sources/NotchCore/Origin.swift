import Foundation

/// D'où vient une bannière. macOS la décrit ainsi : « App, titre, texte », suivi de « depuis l’iPhone » si elle en arrive.
public func origin(of full: String, title: String, subtitle: String, body: String) -> (app: String, phone: Bool) {
    let app = title.isEmpty ? nil : full.range(of: ", " + title).map { String(full[..<$0.lowerBound]) }
    // La mention vient après tout le reste : un message qui finit par « iPhone » ne trompe pas.
    let last = [body, subtitle, title].first { !$0.isEmpty } ?? ""
    let phone = full.hasSuffix("iPhone") && !(full.hasSuffix(last) && !last.isEmpty)
    return (app ?? full.components(separatedBy: ", ").first ?? "", phone)
}
/// Une teinte douce et toujours la même pour un nom, quand l'app n'a pas d'icône sur le Mac.
public func hue(of name: String) -> Double { Double(name.unicodeScalars.reduce(UInt32(7)) { ($0 &* 31 &+ $1.value) % 3600 }) / 3600 }
