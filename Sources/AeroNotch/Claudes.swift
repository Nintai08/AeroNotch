import AppKit
import NotchCore

/// Les Claude ouverts dans des terminaux. Rien ne tourne quand le panneau est fermé.
@MainActor
final class Claudes: ObservableObject {
    struct Window: Identifiable, Equatable {
        var id: pid_t { session.pid }
        let session: ClaudeSession
        let memory: UInt64
        /// nil tant qu'il n'y a pas eu deux mesures.
        var watts: Double?
        let tty: String
        /// Le programme lancé par ce Claude qui prend presque toute la place, comme Unity.
        let heavy: String?
    }
    @Published private(set) var windows: [Window] = []
    /// Ceux qui travaillent, et eux seuls. Suivi même panneau fermé : quelques petits fichiers à relire, sans rien mesurer.
    @Published private(set) var active: [ClaudeSession] = []
    /// Tous ceux qui sont ouverts.
    @Published private(set) var opened = 0
    private var glance: Timer?, glancing = false
    static var idle: Bool {
        get { UserDefaults.standard.object(forKey: "claudeAuRepos") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "claudeAuRepos") }
    }
    func watch() {
        look()
        glance = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        glance?.tolerance = 1
    }
    /// Des Claude inventés, pour les photos : les vrais ne sont plus lus.
    private var staged = false
    func pretend(_ list: [Window]) { staged = true; windows = list; active = list.map(\.session).filter { $0.state == .working }; opened = list.count }
    func look() {
        guard !glancing, !staged else { return }
        glancing = true
        queue.async { [weak self] in
            let all = Self.alive().map(\.0)
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self, !self.staged else { return }
                self.glancing = false
                let busy = Self.idle ? all.filter { $0.state == .working } : []
                if busy != self.active { self.active = busy }
                if all.count != self.opened { self.opened = all.count }
            } }
        }
    }

    private var timer: Timer?
    private var last: (time: Double, energy: [pid_t: UInt64])?
    private var busy = false
    private let queue = DispatchQueue(label: "fr.alexismarx.aeronotch.claude", qos: .userInitiated)

    var working: Int { windows.filter { $0.session.state == .working }.count }
    var memory: UInt64 { windows.reduce(0) { $0 + $1.memory } }
    var watts: Double? { let known = windows.compactMap(\.watts); return known.isEmpty ? nil : known.reduce(0, +) }

    func begin() {
        guard timer == nil else { return }
        measure()
        // La deuxième mesure vient vite : l'énergie est une différence.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in if self?.timer != nil { self?.measure() } }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.measure() } }
    }
    func end() { timer?.invalidate(); timer = nil; last = nil }

    private func measure() {
        guard !busy, !staged else { return }
        busy = true
        let before = last
        queue.async { [weak self] in
            let now = ProcessInfo.processInfo.systemUptime, (found, energy) = Self.read(before, now: now)
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self else { return }
                self.busy = false
                guard !self.staged else { return }
                if self.timer != nil { self.last = (now, energy) }
                let old = Dictionary(uniqueKeysWithValues: self.windows.map { ($0.id, $0.watts) })
                let new = found.map { one -> Window in
                    var one = one
                    // Une mesure saute beaucoup d'une seconde à l'autre : on la lisse.
                    if let was = old[one.id] ?? nil { one.watts = one.watts.map { was * 0.45 + $0 * 0.55 } ?? was }
                    return one
                }
                if new != self.windows { self.windows = new }
                for (pid, _) in self.stops where new.first(where: { $0.id == pid })?.session.state != .working { self.stops[pid] = nil }
            } }
        }
    }

    nonisolated private static func read(_ before: (time: Double, energy: [pid_t: UInt64])?, now: Double) -> ([Window], [pid_t: UInt64]) {
        let alive = alive()
        guard !alive.isEmpty else { return ([], [:]) }
        var parents: [pid_t: pid_t] = [:]
        for pid in pids() { if let info = bsd(pid) { parents[pid] = pid_t(info.pbi_ppid) } }
        var energy: [pid_t: UInt64] = [:]
        let windows = alive.map { session, tty -> Window in
            var memory: UInt64 = 0, spent = 0.0, parts: [String: UInt64] = [:]
            for pid in family(of: session.pid, parents: parents) {
                guard let use = usage(pid) else { continue }
                memory += use.ri_phys_footprint
                if pid != session.pid { parts[program(path(pid)), default: 0] += use.ri_phys_footprint }
                energy[pid] = use.ri_energy_nj
                if let was = before?.energy[pid], use.ri_energy_nj >= was { spent += Double(use.ri_energy_nj - was) / 1e9 }
            }
            return Window(session: session, memory: memory, watts: before.map { spent / max(0.2, now - $0.time) }, tty: tty, heavy: culprit(parts, of: memory)?.name)
        }
        return (windows.sorted { ($0.session.state.rawValue, -$0.session.since) < ($1.session.state.rawValue, -$1.session.since) }, energy)
    }
    /// Les Claude ouverts dans un terminal, avec le nom de ce terminal.
    nonisolated static func alive() -> [(ClaudeSession, String)] {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/sessions")
        let sessions = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }
            .compactMap { (try? Data(contentsOf: $0)).flatMap(ClaudeSession.parse) }
        var alive: [(ClaudeSession, String)] = []
        for session in sessions {
            // La fiche peut survivre à son Claude, et le numéro être repris par un autre programme.
            guard let info = bsd(session.pid), info.e_tdev != UInt32.max, info.e_tdev != 0, path(session.pid).lowercased().contains("claude"), let name = devname(dev_t(bitPattern: info.e_tdev), S_IFCHR) else { continue }
            alive.append((session, String(cString: name)))
        }
        return alive
    }
    /// Le nom d'une app, ou d'un programme sans app.
    nonisolated static func program(_ path: String) -> String {
        ((path.range(of: ".app/").map { String(path[..<$0.lowerBound]) } ?? path) as NSString).lastPathComponent
    }
    nonisolated static func pids() -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: Int(max(0, proc_listallpids(nil, 0))) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return pids.prefix(Int(max(0, count))).filter { $0 > 0 }
    }
    nonisolated static func bsd(_ pid: pid_t) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        return proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size ? info : nil
    }
    nonisolated static func path(_ pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : ""
    }
    nonisolated static func usage(_ pid: pid_t) -> rusage_info_v6? {
        var info = rusage_info_v6()
        let status = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) } }
        return status == 0 ? info : nil
    }

    /// Le programme qui a lancé celui-ci. Entre un Claude et Terminal il y a « login », qui appartient au système :
    /// macOS refuse sa fiche complète, mais donne la courte.
    nonisolated static func parent(_ pid: pid_t) -> pid_t? {
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        return proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size ? pid_t(info.pbsi_ppid) : nil
    }
    /// L'app dont ce Claude occupe une fenêtre : Terminal, ou un autre.
    nonisolated static func owner(_ start: pid_t) -> NSRunningApplication? {
        var pid = start
        for _ in 0..<12 {
            guard let up = parent(pid), up > 1 else { return nil }
            pid = up
            if let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular { return app }
        }
        return nil
    }
    /// L'encoche se referme : on est parti dans le terminal.
    var onShow: () -> Void = {}

    /// Met la fenêtre de ce Claude devant. macOS demande une fois l'autorisation de piloter Terminal.
    func show(_ window: Window) {
        guard let owner = Self.owner(window.id) else { return }
        onShow()
        func front() { if let url = owner.bundleURL { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) } else { owner.activate() } }
        guard owner.bundleIdentifier == "com.apple.Terminal" else { return front() }
        let script = """
        on run argv
        with timeout of 60 seconds
        tell application id "com.apple.Terminal"
            repeat with w in windows
                try
                    repeat with t in tabs of w
                        if tty of t is item 1 of argv then
                            if miniaturized of w then set miniaturized of w to false
                            set selected of t to true
                            set index of w to 1
                            activate
                            return
                        end if
                    end repeat
                end try
            end repeat
            activate
        end tell
        end timeout
        end run
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script, "/dev/" + window.tty]
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
        // Refusé : on montre au moins Terminal.
        process.terminationHandler = { ended in if ended.terminationStatus != 0 { DispatchQueue.main.async { front() } } }
        try? process.run()
    }

    // MARK: Arrêter

    enum Stop { case asked, refused, deaf, elsewhere
        var text: String {
            switch self {
            case .asked: "s’arrête…"
            case .refused: "autorise Aero Notch à piloter Terminal"
            case .deaf: "n’a pas répondu"
            case .elsewhere: "à arrêter dans sa fenêtre"
            }
        }
    }
    /// Ceux qu'on vient d'arrêter, et où ça en est.
    @Published private(set) var stops: [pid_t: Stop] = [:]

    /// Interrompt ce que fait ce Claude, comme la touche Échap. Sa fenêtre et sa conversation restent ouvertes.
    /// Un signal le fermerait : on écrit donc la touche dans son onglet, sans le passer devant.
    func stop(_ window: Window) {
        guard stops[window.id] != .asked else { return }
        guard Self.owner(window.id)?.bundleIdentifier == "com.apple.Terminal" else { return settle(window.id, .elsewhere) }
        stops[window.id] = .asked
        // Échap sous sa forme longue, sans ambiguïté. Terminal ajoute toujours un retour : l'Échap qui le précède en fait
        // un simple saut de ligne, sinon il enverrait le brouillon en cours.
        let script = """
        on run argv
        with timeout of 60 seconds
        tell application id "com.apple.Terminal"
            repeat with w in windows
                try
                    repeat with t in tabs of w
                        if tty of t is item 1 of argv then
                            do script ((character id 27) & "[27u" & (character id 27)) in t
                            return "fait"
                        end if
                    end repeat
                end try
            end repeat
        end tell
        end timeout
        return "absent"
        end run
        """
        let id = window.id, tty = window.tty
        queue.async { [weak self] in
            // Il vient peut-être de finir : la touche n'aurait plus rien à interrompre.
            let busy = Self.alive().contains { $0.0.pid == id && $0.0.state == .working && $0.1 == tty }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self else { return }
                guard busy else { self.stops[id] = nil; return self.measure() }
                let process = Process(), output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); process.arguments = ["-e", script, "/dev/" + tty]
                process.standardOutput = output; process.standardError = FileHandle.nullDevice
                process.terminationHandler = { [weak self] ended in
                    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), fine = ended.terminationStatus == 0 && text.contains("fait")
                    DispatchQueue.main.async { MainActor.assumeIsolated {
                        guard let self else { return }
                        guard fine else { return self.settle(id, .refused) }
                        self.look()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.check(id) }
                    } }
                }
                do { try process.run() } catch { self.settle(id, .refused) }
            } }
        }
    }
    /// A-t-il vraiment cessé de travailler ?
    private func check(_ id: pid_t) {
        guard stops[id] == .asked else { return }
        queue.async { [weak self] in
            let still = Self.alive().contains { $0.0.pid == id && $0.0.state == .working }
            DispatchQueue.main.async { MainActor.assumeIsolated { if still { self?.settle(id, .deaf) } else { self?.stops[id] = nil } } }
        }
    }
    /// Un mot sur ce qui a raté, puis la ligne redevient normale.
    private func settle(_ id: pid_t, _ stop: Stop) {
        stops[id] = stop
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in if self?.stops[id] == stop { self?.stops[id] = nil } }
    }
}
