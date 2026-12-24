import AppKit
import SwiftUI
import NotchCore

/// Ce qu'un geste peut faire. Le nom est gardé avec : une app ou un raccourci n'est pas toujours relu avant.
struct Act: Codable, Hashable, Identifiable {
    let id: String, name: String
    static let none = Act(id: "rien", name: "Rien")

    /// Les familles, dans l'ordre des petits onglets.
    enum Group: String, CaseIterable {
        case windows, sound, mac, capture, edit, notch, apps, mine
        var name: String {
            switch self {
            case .windows: "Fenêtres"
            case .sound: "Son et musique"
            case .mac: "Mac"
            case .capture: "Captures et fichiers"
            case .edit: "Édition et onglets"
            case .notch: "Encoche"
            case .apps: "Ouvrir une app"
            case .mine: "App Raccourcis"
            }
        }
        var symbol: String {
            switch self {
            case .windows: "macwindow"
            case .sound: "music.note"
            case .mac: "laptopcomputer"
            case .capture: "camera.viewfinder"
            case .edit: "text.cursor"
            case .notch: "rectangle.topthird.inset.filled"
            case .apps: "square.grid.2x2.fill"
            case .mine: "square.2.layers.3d.fill"
            }
        }
        var rgb: RGB {
            switch self {
            case .windows: RGB(0.45, 0.72, 1)
            case .sound: RGB(1, 0.50, 0.66)
            case .mac: RGB(0.76, 0.67, 1)
            case .capture: RGB(1, 0.84, 0.42)
            case .edit: RGB(0.50, 0.90, 0.72)
            case .notch: RGB(0.60, 0.88, 1)
            case .apps: RGB(0.92, 0.94, 1)
            case .mine: RGB(0.98, 0.50, 0.82)
            }
        }
    }
    private struct Sort { let id, name, symbol: String; let group: Group }
    /// Tout ce qui se lance d'une touche. L'ordre est celui de la liste.
    private static let sorts: [Sort] = {
        func all(_ group: Group, _ rows: [(String, String, String)]) -> [Sort] { rows.map { Sort(id: $0.0, name: $0.1, symbol: $0.2, group: group) } }
        return all(.windows, [
            ("mission", "Mission Control", "rectangle.3.group"), ("fenetres", "Fenêtres de l’app", "macwindow.on.rectangle"), ("bureau", "Voir le bureau", "menubar.dock.rectangle"),
            ("apps", "Apps", "square.grid.3x3.fill"), ("spotlight", "Spotlight", "magnifyingglass"), ("precedente", "App précédente", "arrow.left.arrow.right"),
            ("gauche", "Moitié gauche", "rectangle.lefthalf.filled"), ("droite", "Moitié droite", "rectangle.righthalf.filled"), ("haut", "Moitié haute", "rectangle.tophalf.filled"), ("bas", "Moitié basse", "rectangle.bottomhalf.filled"),
            ("agrandir", "Agrandir", "rectangle.fill"), ("centrer", "Centrer", "rectangle.center.inset.filled"), ("pleinecran", "Plein écran", "arrow.up.left.and.arrow.down.right"),
            ("bureaugauche", "Bureau à gauche", "arrow.left.square.fill"), ("bureaudroite", "Bureau à droite", "arrow.right.square.fill"),
            ("reduire", "Réduire", "minus.rectangle"), ("masquerapp", "Masquer l’app", "eye.slash"), ("masquerautres", "Masquer les autres", "rectangle.on.rectangle.slash"),
            ("fermer", "Fermer la fenêtre", "xmark.square"), ("quitter", "Quitter l’app", "power")])
        + all(.sound, [
            ("aimer", "J’aime ce morceau", "heart.fill"), ("lecture", "Lecture / pause", "playpause.fill"), ("suivant", "Morceau suivant", "forward.end.fill"), ("precedent", "Morceau précédent", "backward.end.fill"),
            ("reculer", "Reculer de 10 s", "gobackward.10"), ("avancer", "Avancer de 10 s", "goforward.10"), ("lecteur", "Ouvrir le lecteur", "music.note.list"),
            ("muet", "Couper le son", "speaker.slash.fill"), ("micro", "Couper le micro", "mic.slash.fill"), ("sortie", "Changer de sortie", "airplay.audio")])
        + all(.mac, [
            ("sombre", "Mode sombre", "circle.lefthalf.filled"), ("nightshift", "Night Shift", "sunset.fill"), ("truetone", "True Tone", "circle.hexagongrid.fill"),
            ("veille", "Garder allumé", "cup.and.saucer.fill"), ("economiseur", "Économiseur", "sparkles.tv"), ("ecran", "Éteindre l’écran", "moon.zzz.fill"),
            ("verrouiller", "Verrouiller", "lock.fill"), ("suspendre", "Suspendre", "powersleep"), ("wifi", "Wi-Fi", "wifi"), ("bluetooth", "Bluetooth", "antenna.radiowaves.left.and.right"),
            ("notifications", "Notifications", "bell.badge.fill"), ("controle", "Centre de contrôle", "switch.2"), ("reglages", "Réglages Système", "gearshape.fill")])
        + all(.capture, [
            ("capture", "Capture d’écran", "camera.viewfinder"), ("toutecran", "Tout l’écran", "display"), ("zone", "Capturer une zone", "rectangle.dashed"), ("copiezone", "Copier une zone", "crop"),
            ("textezone", "Copier un texte à l’écran", "text.viewfinder"), ("pipette", "Copier une couleur", "eyedropper.halffull"),
            ("airdrop", "AirDrop", "dot.radiowaves.left.and.right"), ("telechargements", "Téléchargements", "arrow.down.circle.fill"), ("corbeille", "Corbeille", "trash.fill")])
        + all(.edit, [
            ("copier", "Copier", "doc.on.doc"), ("coller", "Coller", "doc.on.clipboard"), ("collerbrut", "Coller sans style", "textformat"), ("annuler", "Annuler", "arrow.uturn.backward"), ("retablir", "Rétablir", "arrow.uturn.forward"),
            ("tout", "Tout sélectionner", "character.textbox"), ("chercher", "Rechercher", "text.magnifyingglass"), ("emojis", "Emojis", "face.smiling"), ("actualiser", "Actualiser", "arrow.clockwise"),
            ("onglet", "Nouvel onglet", "plus.square.on.square"), ("rouvrir", "Rouvrir l’onglet", "arrow.uturn.backward.square"), ("ongletsuivant", "Onglet suivant", "arrow.right.to.line"), ("ongletprecedent", "Onglet précédent", "arrow.left.to.line")])
        + all(.notch, [
            ("note", "Nouvelle note", "square.and.pencil"), ("minuteur", "Minuteur", "timer"), ("chrono", "Chronomètre", "stopwatch"), ("concentration", "Concentration", "moon.fill"),
            ("ouvrir", "Ouvrir l’encoche", "rectangle.topthird.inset.filled"), ("fichiers", "Fichiers posés", "tray.full.fill"), ("batteries", "Batteries", "battery.100percent"), ("memoire", "Mémoire", "memorychip.fill"),
            ("claude", "Mes Claude", "asterisk"), ("masquer", "Masquer l’encoche", "eye.slash.fill")])
    }()
    private static let sorted = Dictionary(uniqueKeysWithValues: sorts.map { ($0.id, $0) })
    static func list(_ group: Group) -> [Act] { sorts.filter { $0.group == group }.map { Act(id: $0.id, name: $0.name) } }
    static var everything: [Act] { sorts.map { Act(id: $0.id, name: $0.name) } }

    /// Pour un doigt glissé le long d'un bord.
    static let sliders: [Act] = [Act(id: "volume", name: "Volume"), Act(id: "luminosite", name: "Luminosité"), Act(id: "clavier", name: "Clavier"), Act(id: "morceau", name: "Avancer le morceau"), Act(id: "gain", name: "Niveau du micro")]
    static let first: [Place: Act] = [Place(.topLeft, .twice): find("mission"), Place(.topRight, .twice): find("capture"), Place(.bottomLeft, .twice): find("bureau"), Place(.bottomRight, .twice): find("apps"),
                                      Place(.left, .slide): find("luminosite"), Place(.right, .slide): find("volume"), Place(.top, .slide): find("clavier")]
    static func find(_ id: String) -> Act { sorted[id].map { Act(id: $0.id, name: $0.name) } ?? sliders.first { $0.id == id } ?? none }

    var shortcut: String? { id.hasPrefix("raccourci:") ? String(id.dropFirst(10)) : nil }
    /// Le chemin de l'app à ouvrir.
    var app: String? { id.hasPrefix("app:") ? String(id.dropFirst(4)) : nil }
    var group: Group? { shortcut != nil ? .mine : app != nil ? .apps : Self.sorted[id]?.group }
    /// La vraie icône de l'app.
    @MainActor var icon: NSImage? { app.map { NSWorkspace.shared.icon(forFile: $0) } }
    var kind: Level.Kind? { switch id { case "volume": .volume; case "luminosite": .brightness; case "clavier": .keyboard; case "morceau": .track; case "gain": .mic; default: nil } }
    var symbol: String {
        switch id {
        case "rien": "nosign"
        case "volume": "speaker.wave.3.fill"
        case "luminosite": "sun.max.fill"
        case "clavier": "light.max"
        case "morceau": "music.note"
        case "gain": "mic.fill"
        default: app != nil ? "app.fill" : Self.sorted[id]?.symbol ?? "square.2.layers.3d.fill"
        }
    }
    var rgb: RGB {
        switch id {
        case "rien": RGB(0.75, 0.75, 0.78)
        case "spotlight", "volume": RGB(0.92, 0.94, 1)
        case "note", "luminosite": RGB(1, 0.84, 0.42)
        case "muet", "verrouiller", "fermer", "quitter": RGB(1, 0.56, 0.46)
        case "micro": RGB(1, 0.40, 0.40)
        case "aimer": RGB(1, 0.42, 0.60)
        case "concentration": RGB(0.76, 0.67, 1)
        case "claude": RGB(0.93, 0.55, 0.42)
        case "clavier": RGB(0.60, 0.88, 1)
        case "morceau": RGB(1, 0.50, 0.66)
        case "gain": RGB(0.50, 0.90, 0.72)
        default: group?.rgb ?? RGB(0.98, 0.50, 0.82)
        }
    }
    var tone: Color { Color(rgb) }
}

/// Le dessin d'une action : son symbole, ou l'icône de l'app.
struct ActIcon: View {
    let act: Act
    let size: CGFloat
    var color: Color?
    var body: some View {
        if let icon = act.icon { Image(nsImage: icon).resizable().interpolation(.high).frame(width: size * 1.6, height: size * 1.6) }
        else { Image(systemName: act.symbol).font(.system(size: size, weight: .semibold)).foregroundStyle(color ?? act.tone).contentTransition(.symbolEffect(.replace)) }
    }
}

/// Les réglages de la page, et ce qu'elle montre en direct.
@MainActor
final class PadModel: ObservableObject {
    @Published private(set) var acts: [Place: Act] = Act.first
    /// L'endroit qu'on est en train de régler, et le geste : l'un pour les coins, l'autre pour les bords.
    @Published private(set) var zone: Zone = .topLeft
    @Published private(set) var cornerWay = Way.twice
    @Published private(set) var edgeWay = Way.slide
    /// La famille affichée. Elle ne suit l'action choisie que lorsqu'on change d'endroit ou de geste : sinon on ne pourrait pas regarder les autres.
    @Published var group = Act.Group.windows
    @Published var finger: CGPoint?
    /// Celui qui vient de servir s'allume un instant.
    @Published var lit: Zone?
    /// Les raccourcis de l'app Raccourcis, et les apps du Mac.
    @Published private(set) var mine: [Act] = []
    @Published private(set) var apps: [Act] = []
    var saving = true
    var onChange: () -> Void = {}

    private static let key = "gestesTrackpad", old = "raccourcisTrackpad"
    init() {
        let store = UserDefaults.standard
        if let data = store.data(forKey: Self.key), let saved = try? JSONDecoder().decode([String: Act].self, from: data) {
            for (key, act) in saved { if let place = Place(key: key) { acts[place] = act } }
        } else if let data = store.data(forKey: Self.old), let saved = try? JSONDecoder().decode([Zone: Act].self, from: data) {
            // Les réglages d'avant les trois touches : un seul geste par endroit.
            for (zone, act) in saved { acts[Place(zone, zone.isCorner ? .twice : .slide)] = act }
        }
        look(at: zone)
    }
    func way(_ zone: Zone) -> Way { zone.isCorner ? cornerWay : edgeWay }
    var place: Place { Place(zone, way(zone)) }
    /// Pour les images : ce que l'app propose au départ, pas les réglages de quelqu'un.
    func reset() { acts = Act.first }
    func act(_ place: Place) -> Act { acts[place] ?? .none }
    var live: Set<Place> { Set(Place.all.filter { act($0) != .none }) }
    /// La page se met sur ce geste.
    func look(at place: Place) {
        zone = place.zone
        if place.zone.isCorner { cornerWay = place.way } else { edgeWay = place.way }
        if let its = act(place).group { group = its }
    }
    func look(at zone: Zone) { look(at: Place(zone, way(zone))) }
    func set(_ act: Act) {
        acts[place] = act
        if saving { UserDefaults.standard.set(try? JSONEncoder().encode(Dictionary(uniqueKeysWithValues: acts.map { ($0.key.key, $0.value) })), forKey: Self.key) }
        onChange()
    }
    func readMine() async {
        let text = await Task.detached { Run.read("/usr/bin/shortcuts", ["list", "--show-identifiers"]) }.value
        let found = text.split(separator: "\n").compactMap { line -> Act? in
            guard line.hasSuffix(")"), let open = line.lastIndex(of: "("), line.distance(from: open, to: line.endIndex) == 38 else { return nil }
            return Act(id: "raccourci:" + line[line.index(after: open)...].dropLast(), name: line[..<open].trimmingCharacters(in: .whitespaces))
        }
        if found != mine { mine = found }
    }
    func readApps() async {
        let found = await Task.detached { Self.installed() }.value
        if found != apps { apps = found }
    }
    /// Les apps des dossiers Applications, et de leurs sous-dossiers.
    nonisolated static func installed() -> [Act] {
        let files = FileManager.default, home = files.homeDirectoryForCurrentUser.path
        var paths: [String] = []
        func look(_ folder: String, deep: Bool) {
            for name in (try? files.contentsOfDirectory(atPath: folder)) ?? [] where !name.hasPrefix(".") {
                let path = folder + "/" + name
                if name.hasSuffix(".app") { paths.append(path) }
                else if deep, (try? files.attributesOfItem(atPath: path)[.type] as? FileAttributeType) == .typeDirectory { look(path, deep: false) }
            }
        }
        for folder in ["/Applications", "/System/Applications", home + "/Applications"] { look(folder, deep: true) }
        return paths.map { path in
            let name = files.displayName(atPath: path)
            return Act(id: "app:" + path, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// Lance les programmes de macOS dont on a besoin.
enum Run {
    static func read(_ path: String, _ arguments: [String]) -> String {
        let process = Process(), out = Pipe()
        process.executableURL = URL(fileURLWithPath: path); process.arguments = arguments
        process.standardOutput = out; process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
    static func start(_ path: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path); process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
        try? process.run()
    }
    /// Mission Control et le bureau, demandés au Dock.
    static func dock(_ message: String) {
        guard let send = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification") else { return }
        unsafeBitCast(send, to: (@convention(c) (CFString, Int32) -> Void).self)("com.apple.\(message)" as CFString, 0)
    }
    static func lock() {
        guard let library = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_NOW), let run = dlsym(library, "SACLockScreenImmediate") else { return }
        _ = unsafeBitCast(run, to: (@convention(c) () -> Int32).self)()
    }
    /// Un raccourci clavier de macOS (Réglages › Clavier › Raccourcis), avec les touches que l'utilisateur lui a données.
    /// Faux s'il est éteint dans les Réglages.
    @discardableResult static func hotkey(_ id: Int, code: Int, flags: CGEventFlags) -> Bool {
        let one = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys")?["\(id)"] as? [String: Any]
        if one?["enabled"] as? Bool == false { return false }
        let set = (one?["value"] as? [String: Any])?["parameters"] as? [Int], known = set.map { $0.count > 2 && $0[1] < 65535 } == true
        press(known ? set![1] : code, known ? CGEventFlags(rawValue: UInt64(set![2])) : flags)
        return true
    }
    static func press(_ code: Int, _ flags: CGEventFlags) {
        // Une vraie flèche du clavier porte aussi ces deux marques.
        let flags = (123...126).contains(code) ? flags.union([.maskSecondaryFn, .maskNumericPad]) : flags
        for down in [true, false] { let key = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: down); key?.flags = flags; key?.post(tap: .cghidEventTap) }
    }
    /// ⌘ et une lettre, là où elle est sur ce clavier : le Z d'un clavier français n'est pas à la place du Z américain.
    static func command(_ letter: String, shift: Bool = false) { if let code = Letters.code(letter) { press(code, shift ? [.maskCommand, .maskShift] : .maskCommand) } }
    static func open(_ path: String) { NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration()) }
}

/// La lumière du clavier (fonctions privées de macOS).
enum Keys {
    nonisolated(unsafe) private static let client: NSObject? = {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        return (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type)?.init()
    }()
    private static let board: UInt64? = {
        let ask = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard let client, client.responds(to: ask), client.responds(to: NSSelectorFromString("setBrightness:forKeyboard:")), client.responds(to: NSSelectorFromString("brightnessForKeyboard:")) else { return nil }
        return (client.perform(ask)?.takeRetainedValue() as? [NSNumber])?.first?.uint64Value
    }()
    static var value: Double? {
        guard let client, let board else { return nil }
        let get = NSSelectorFromString("brightnessForKeyboard:")
        return Double(unsafeBitCast(client.method(for: get), to: (@convention(c) (AnyObject, Selector, UInt64) -> Float).self)(client, get, board))
    }
    static func set(_ value: Double) {
        guard let client, let board else { return }
        let put = NSSelectorFromString("setBrightness:forKeyboard:")
        _ = unsafeBitCast(client.method(for: put), to: (@convention(c) (AnyObject, Selector, Float, UInt64) -> Bool).self)(client, put, Float(value), board)
    }
}
