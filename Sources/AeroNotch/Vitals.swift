import AppKit
import IOKit.ps
import NotchCore

/// Une app et tout ce qu'elle a lancé.
struct Load: Sendable {
    let name: String
    let path: String?           // nil pour Claude
    var watts = 0.0
    var memory: UInt64 = 0
    /// Ce que Claude a lancé, programme par programme.
    var parts: [String: UInt64] = [:]
}

/// Surveille le Mac : un coup d'œil toutes les 20 secondes, et les apps seulement quand il faut en nommer une.
@MainActor
final class Vitals {
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "alertes") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "alertes") }
    }
    static var saving = true
    /// L'encoche est libre pour montrer une alerte.
    var free: () -> Bool = { false }
    /// L'app qui joue de la musique n'est pas une app oubliée.
    var playing: () -> String? = { nil }
    var onAlert: (Notice, @escaping () -> Void) -> Void = { _, _ in }
    var showClaude: () -> Void = {}
    var headphones: (@escaping @MainActor ((volume: Double, playing: Bool)?) -> Void) -> Void = { _ in }
    var lower: (Double) -> Void = { _ in }

    private var watch = Watch(told: UserDefaults.standard.dictionary(forKey: "alertesDites") as? [String: Double] ?? [:])
    private var ears = Ears(), earTimer: Timer?
    private var timer: Timer?, lastLoads = Date(), busy = false
    private let queue = DispatchQueue(label: "fr.alexismarx.aeronotch.sante", qos: .utility)

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        timer?.tolerance = 4
        earTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { if Self.on { self?.headphones { self?.listen($0) } } } }
        earTimer?.tolerance = 1
    }
    func stop() { timer?.invalidate(); earTimer?.invalidate() }
    func listen(_ heard: (volume: Double, playing: Bool)?) {
        let now = Date().timeIntervalSince1970
        guard ears.hear(volume: heard?.volume ?? 0, playing: heard?.playing ?? false, now: now), let heard, free() else { return }
        ears.tell(now: now)
        onAlert(Self.loud(heard.volume)) { [weak self] in self?.lower(Ears.calm) }
    }
    nonisolated static func loud(_ volume: Double) -> Notice {
        Notice(kind: .problem, symbol: "ear.trianglebadge.exclamationmark", title: "Son trop fort", value: "\(Int((volume * 100).rounded())) %, pense à tes oreilles", action: "Baisser", arrival: .warning)
    }
    private func look() {
        guard Self.on, !busy else { return }
        queue.async { [weak self] in
            let health = Self.read()
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.judge(health) } }
        }
    }
    func judge(_ health: Health) {
        let now = Date().timeIntervalSince1970, trouble = watch.next(health, now: now)
        guard !busy, free() else { return }
        if let trouble {
            // Pour la chaleur et la mémoire, on cherche qui en est la cause.
            guard trouble == .hot || trouble == .memory else { return say(trouble, health, nil) }
            measure { [weak self] loads in
                let top = trouble == .hot ? loads.max { $0.watts < $1.watts } : loads.max { $0.memory < $1.memory }
                self?.say(trouble, health, top)
            }
        } else if !health.plugged, Date().timeIntervalSince(lastLoads) > 600 {
            lastLoads = Date()
            measure { [weak self] loads in
                guard let self else { return }
                let front = NSWorkspace.shared.frontmostApplication, music = self.playing()
                let hidden = loads.filter { load in
                    guard let path = load.path else { return !Self.isTerminal(front?.bundleIdentifier) }
                    return path != front?.bundleURL?.path && (music == nil || Bundle(path: path)?.bundleIdentifier != music)
                }
                guard let hog = hidden.max(by: { $0.watts < $1.watts }), hog.watts >= Watch.hogWatts, self.watch.due(.hog(hog.name), now: now) else { return }
                self.say(.hog(hog.name), health, hog)
            }
        }
    }
    private func measure(_ done: @escaping @MainActor ([Load]) -> Void) {
        busy = true
        queue.async { [weak self] in
            let loads = Self.loads(during: 2)
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.busy = false; done(loads) } }
        }
    }

    private func say(_ trouble: Trouble, _ health: Health, _ load: Load?) {
        guard free() else { return }
        watch.tell(trouble, now: Date().timeIntervalSince1970)
        if Self.saving { UserDefaults.standard.set(watch.told, forKey: "alertesDites") }
        let (label, act) = remedy(load)
        switch trouble {
        case .battery: onAlert(Notice(kind: .problem, symbol: "battery.25percent", title: "Batterie presque vide", value: "\(health.percent ?? 0) %, branche le chargeur", arrival: .danger), {})
        case .hot: onAlert(Notice(kind: .problem, symbol: "thermometer.high", title: "Le Mac chauffe", value: "\(Int(health.chip ?? 0)) °C" + (load.map { ", surtout \($0.name)" } ?? ""), action: label, arrival: .danger), act)
        case .memory: onAlert(Notice(kind: .problem, symbol: "memorychip.fill", title: "Mémoire saturée", value: load.map { l in culprit(l.parts, of: l.memory).map { "\($0.name), lancé par Claude : \(memoryText($0.memory))" } ?? "\(l.name) prend \(memoryText(l.memory))" } ?? "Ferme quelques apps", action: label, arrival: .danger), act)
        case .disk: onAlert(Notice(kind: .problem, symbol: "internaldrive.fill", title: "Disque presque plein", value: freeText(health.free ?? 0), action: "Voir", arrival: .warning)) {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.Storage")!) }
        case .hog(let name): onAlert(Notice(kind: .problem, symbol: "bolt.badge.clock.fill", title: "\(name) vide la batterie", value: "\(wattText(load?.watts ?? 0)) en arrière-plan", action: label, arrival: .warning), act)
        }
    }
    /// Quitter l'app en cause, comme ⌘Q : elle demande d'enregistrer s'il le faut. Jamais Terminal ni le Finder ; Claude se montre, il ne se ferme pas.
    private func remedy(_ load: Load?) -> (String, () -> Void) {
        guard let load else { return ("Voir", Self.monitor) }
        guard let path = load.path else { return ("Voir", showClaude) }
        guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL?.path == path && $0.activationPolicy == .regular }), Self.canQuit(app.bundleIdentifier) else { return ("Voir", Self.monitor) }
        return ("Quitter", { app.terminate() })
    }
    private static func monitor() { NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"), configuration: .init()) }
    private static func isTerminal(_ id: String?) -> Bool { ["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "com.microsoft.VSCode"].contains(id ?? "") }
    static func canQuit(_ id: String?) -> Bool { !isTerminal(id) && id != "com.apple.finder" && id != Bundle.main.bundleIdentifier }

    // MARK: Mesures

    nonisolated static func read() -> Health {
        var health = Health(chip: Heat.chip())
        health.free = (try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage
        var level: Int32 = 1, size = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 { health.pressure = Int(level) }
        if let battery = Battery.read() { health.percent = battery.level; health.plugged = battery.plugged }
        return health
    }

    /// Les apps, avec leurs programmes cachés. Deux mesures : l'énergie est une différence.
    nonisolated static func loads(during seconds: Double) -> [Load] {
        let first = sample(), start = ProcessInfo.processInfo.systemUptime
        Thread.sleep(forTimeInterval: seconds)
        let second = sample(), time = max(0.2, ProcessInfo.processInfo.systemUptime - start)
        var parents: [pid_t: pid_t] = [:]
        for pid in second.keys { if let info = Claudes.bsd(pid) { parents[pid] = pid_t(info.pbi_ppid) } }
        let claude = Claudes.alive().reduce(into: Set<pid_t>()) { $0.formUnion(family(of: $1.0.pid, parents: parents)) }

        var all: [String: Load] = [:]
        for (pid, now) in second {
            // Ce que lance un Claude compte pour lui, même une app.
            let app = claude.contains(pid) ? nil : now.path.range(of: ".app/").map { String(now.path[..<$0.lowerBound]) + ".app" }
            guard app != nil || claude.contains(pid) else { continue }
            let key = app ?? "claude"
            var load = all[key] ?? Load(name: app.map { FileManager.default.displayName(atPath: $0).replacingOccurrences(of: ".app", with: "") } ?? "Claude", path: app)
            load.memory += now.memory
            if app == nil, !now.path.lowercased().contains("/claude") { load.parts[Claudes.program(now.path), default: 0] += now.memory }
            if let before = first[pid], before.path == now.path, now.energy >= before.energy { load.watts += Double(now.energy - before.energy) / 1e9 / time }
            all[key] = load
        }
        return Array(all.values)
    }
    nonisolated private static func sample() -> [pid_t: (energy: UInt64, memory: UInt64, path: String)] {
        var found: [pid_t: (energy: UInt64, memory: UInt64, path: String)] = [:]
        for pid in Claudes.pids() { if let use = Claudes.usage(pid) { found[pid] = (use.ri_energy_nj, use.ri_phys_footprint, Claudes.path(pid)) } }
        return found
    }
}

/// La température de la puce, par les capteurs internes (fonctions privées de macOS, comme dans Cyril).
enum Heat {
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias GetFloat = @convention(c) (AnyObject, Int32) -> Double
    nonisolated(unsafe) private static let iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
    private static func symbol<T>(_ name: String, _ type: T.Type) -> T? { iokit.flatMap { dlsym($0, name) }.map { unsafeBitCast($0, to: type) } }

    /// Les capteurs de la puce, cherchés une seule fois.
    nonisolated(unsafe) private static let probes: (client: AnyObject, services: [AnyObject])? = {
        guard let create = symbol("IOHIDEventSystemClientCreate", Create.self), let match = symbol("IOHIDEventSystemClientSetMatching", SetMatching.self),
              let services = symbol("IOHIDEventSystemClientCopyServices", CopyServices.self), let property = symbol("IOHIDServiceClientCopyProperty", CopyProperty.self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue() else { return nil }
        _ = match(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let all = services(client)?.takeRetainedValue() as? [AnyObject] ?? []
        return (client, all.filter { (property($0, "Product" as CFString)?.takeRetainedValue() as? String)?.contains("tdie") == true })
    }()
    static func chip() -> Double? {
        guard let probes, let event = symbol("IOHIDServiceClientCopyEvent", CopyEvent.self), let value = symbol("IOHIDEventGetFloatValue", GetFloat.self) else { return nil }
        // 15 : température. Un capteur débranché raconte n'importe quoi.
        return probes.services.compactMap { event($0, 15, 0, 0)?.takeRetainedValue() }.map { value($0, 15 << 16) }.filter { $0 > 5 && $0 < 130 }.max()
    }
}
