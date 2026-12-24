import AppKit
import SwiftUI
import NotchCore

/// Ce qu'un geste peut faire. Le nom est gardé avec : un raccourci de l'app Raccourcis n'est pas toujours relu avant.
struct Act: Codable, Hashable, Identifiable {
    let id: String, name: String
    static let none = Act(id: "rien", name: "Rien")
    /// Pour les coins.
    static let quick: [Act] = [Act(id: "mission", name: "Mission Control"), Act(id: "fenetres", name: "Fenêtres de l’app"), Act(id: "bureau", name: "Voir le bureau"), Act(id: "apps", name: "Apps"), Act(id: "spotlight", name: "Spotlight"),
        Act(id: "capture", name: "Capture d’écran"), Act(id: "lecture", name: "Lecture / pause"), Act(id: "suivant", name: "Morceau suivant"), Act(id: "muet", name: "Couper le son"), Act(id: "micro", name: "Couper le micro"),
        Act(id: "sombre", name: "Mode sombre"), Act(id: "note", name: "Nouvelle note"), Act(id: "concentration", name: "Concentration"), Act(id: "ecran", name: "Éteindre l’écran"), Act(id: "verrouiller", name: "Verrouiller")]
    /// Pour les bords.
    static let sliders: [Act] = [Act(id: "volume", name: "Volume"), Act(id: "luminosite", name: "Luminosité"), Act(id: "clavier", name: "Clavier")]
    static let first: [Zone: Act] = [.topLeft: find("mission"), .topRight: find("capture"), .bottomLeft: find("bureau"), .bottomRight: find("apps"), .left: find("luminosite"), .right: find("volume"), .top: find("clavier"), .bottom: none]
    static func find(_ id: String) -> Act { (quick + sliders).first { $0.id == id } ?? none }

    var shortcut: String? { id.hasPrefix("raccourci:") ? String(id.dropFirst(10)) : nil }
    var kind: Level.Kind? { switch id { case "volume": .volume; case "luminosite": .brightness; case "clavier": .keyboard; default: nil } }
    var symbol: String {
        switch id {
        case "rien": "nosign"
        case "mission": "rectangle.3.group"
        case "fenetres": "macwindow.on.rectangle"
        case "bureau": "menubar.dock.rectangle"
        case "apps": "square.grid.3x3.fill"
        case "spotlight": "magnifyingglass"
        case "capture": "camera.viewfinder"
        case "lecture": "playpause.fill"
        case "suivant": "forward.end.fill"
        case "muet": "speaker.slash.fill"
        case "micro": "mic.slash.fill"
        case "sombre": "circle.lefthalf.filled"
        case "note": "square.and.pencil"
        case "concentration": "moon.fill"
        case "ecran": "moon.zzz.fill"
        case "verrouiller": "lock.fill"
        case "volume": "speaker.wave.3.fill"
        case "luminosite": "sun.max.fill"
        case "clavier": "light.max"
        default: "square.2.layers.3d.fill"
        }
    }
    var rgb: RGB {
        switch id {
        case "rien": RGB(0.75, 0.75, 0.78)
        case "mission", "fenetres", "bureau", "apps": RGB(0.45, 0.72, 1)
        case "spotlight", "volume": RGB(0.92, 0.94, 1)
        case "capture", "note", "luminosite": RGB(1, 0.84, 0.42)
        case "lecture", "suivant": RGB(1, 0.50, 0.66)
        case "muet", "micro", "verrouiller": RGB(1, 0.56, 0.46)
        case "sombre", "concentration", "ecran": RGB(0.76, 0.67, 1)
        case "clavier": RGB(0.60, 0.88, 1)
        default: RGB(0.98, 0.50, 0.82)
        }
    }
    var tone: Color { Color(rgb) }
}

/// Les réglages de la page, et ce qu'elle montre en direct.
@MainActor
final class PadModel: ObservableObject {
    @Published private(set) var acts: [Zone: Act] = Act.first
    /// L'endroit qu'on est en train de régler.
    @Published var zone: Zone = .topLeft
    @Published var finger: CGPoint?
    /// Celui qui vient de servir s'allume un instant.
    @Published var lit: Zone?
    /// Les raccourcis de l'app Raccourcis.
    @Published private(set) var mine: [Act] = []
    var saving = true
    var onChange: () -> Void = {}

    init() { if let data = UserDefaults.standard.data(forKey: "raccourcisTrackpad"), let saved = try? JSONDecoder().decode([Zone: Act].self, from: data) { acts.merge(saved) { $1 } } }
    func act(_ zone: Zone) -> Act { acts[zone] ?? .none }
    var live: Set<Zone> { Set(Zone.allCases.filter { act($0) != .none }) }
    func set(_ act: Act) {
        acts[zone] = act
        if saving { UserDefaults.standard.set(try? JSONEncoder().encode(acts), forKey: "raccourcisTrackpad") }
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
    /// Spotlight n'a pas d'autre porte que son raccourci clavier : celui des Réglages, ⌘ espace en général.
    static func spotlight() {
        let keys = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys")?["64"] as? [String: Any]
        let set = (keys?["value"] as? [String: Any])?["parameters"] as? [Int]
        let code = CGKeyCode(set.flatMap { $0.count > 2 ? $0[1] : nil } ?? 49), flags = CGEventFlags(rawValue: UInt64(set.flatMap { $0.count > 2 ? $0[2] : nil } ?? 1 << 20))
        for down in [true, false] { let key = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down); key?.flags = flags; key?.post(tap: .cghidEventTap) }
    }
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
