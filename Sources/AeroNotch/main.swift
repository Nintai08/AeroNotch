import AppKit
import CoreBluetooth
import NotchCore

// Essais : AeroNotch --show open|announce|compact|note|chargeur|casque|disque|ecran|batterie   garde un visage affiché.
//            avec --page music|files|tools|timer|stopwatch|batteries|memory|focus|claude, --minuteur 25, --fichiers a.png b.pdf
//            --instant 0.4 fige l'animation de branchement ; --branchements en joue trois de suite.
//          AeroNotch --parcours   rejoue le trajet d'une souris simulée et écrit ce qui se passe.
extension Notice {
    static var samples: [String: Notice] {
        ["chargeur": Notice(kind: .power, symbol: "bolt.fill", title: "En charge", value: "Chargeur 30 W", level: 0.73, arrival: .charger),
         "casque": Notice(kind: .device, symbol: "airpods.pro", title: "AirPods Pro", value: "Connecté", level: 0.78, arrival: .wireless),
         "disque": Notice(kind: .device, symbol: "externaldrive.fill", title: "Photos de vacances", value: "12 Go libres", arrival: .plugged),
         "ecran": Notice(kind: .device, symbol: "display", title: "Studio Display", value: "5120 × 2880", arrival: .screen),
         "chauffe": Notice(kind: .problem, symbol: "thermometer.high", title: "Le Mac chauffe", value: "97 °C, surtout Unity", action: "Quitter", arrival: .danger),
         "memoire": Notice(kind: .problem, symbol: "memorychip.fill", title: "Mémoire saturée", value: "Google Chrome prend 6,2 Go", action: "Quitter", arrival: .danger),
         "fort": Vitals.loud(0.9),
         "plein": Notice(kind: .problem, symbol: "internaldrive.fill", title: "Disque presque plein", value: "8 Go libres", action: "Voir", arrival: .warning),
         "vide": Notice(kind: .problem, symbol: "bolt.badge.clock.fill", title: "Claude vide la batterie", value: "8,4 W en arrière-plan", action: "Voir", arrival: .warning),
         "batterie": Notice(kind: .power, symbol: "battery.50percent", title: "Faible", value: "18 %", level: 0.18)]
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let island = Island()
    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--show"), args.count > i + 1 {
            let wanted = args[i + 1]
            let sample = Notice.samples[wanted]
            island.forced = sample != nil ? .notice : Face(rawValue: wanted)
            // --show volume|casque-fort|muet|lumiere, avec --a 0.6
            let at = args.firstIndex(of: "--a").flatMap { args.count > $0 + 1 ? Double(args[$0 + 1]) : nil } ?? 0.6
            let levels = ["volume": Level(kind: .volume, value: at, symbol: "speaker.wave.3.fill"), "casque-fort": Level(kind: .volume, value: 0.88, symbol: "airpods.pro", ears: true),
                          "muet": Level(kind: .volume, value: at, muted: true, symbol: "speaker.slash.fill"), "lumiere": Level(kind: .brightness, value: at, symbol: "sun.max.fill")]
            if let level = levels[wanted] { island.forced = .level; island.demo(level: level) }
            if let sample { island.demo(sample, frozen: args.firstIndex(of: "--instant").flatMap { args.count > $0 + 1 ? Double(args[$0 + 1]) : nil }) }
        }
        // AeroNotch --debit : trois tests rapides de suite, pour juger de leur régularité.
        if args.contains("--debit") {
            Task {
                for _ in 0..<3 {
                    let start = Date(), reach = await Probe.reach(), ping = await Probe.ping(), speed = await Probe.speed(limit: 25_000_000) { _ in }
                    print("\(reach), \(ping.map { "\($0) ms" } ?? "?"), \(speed.map { speedText($0).number + " " + speedText($0).unit } ?? "?"), en \(String(format: "%.1f", Date().timeIntervalSince(start))) s")
                }
                exit(0)
            }
            return
        }
        if let i = args.firstIndex(of: "--gestes"), args.count > i + 1, let time = Double(args[i + 1]) {
            var count: [String: Int] = [:]
            Pad.shared.onEvent = { event in switch event { case .tap(let z): count["2 touches \(z.rawValue)", default: 0] += 1; case .triple(let z): count["3 touches \(z.rawValue)", default: 0] += 1; case .begin(let z, _): count["glissé \(z.rawValue)", default: 0] += 1; default: break } }
            Pad.shared.listen(Set(Place.all))
            DispatchQueue.main.asyncAfter(deadline: .now() + time) { print(count.isEmpty ? "aucun geste" : count.map { "\($0) × \($1)" }.sorted().joined(separator: "\n")); exit(0) }
            return
        }
        // AeroNotch --actes : ce que les raccourcis proposent, les dessins qui manqueraient, et ce que ce Mac sait faire. Ne lance rien.
        if args.contains("--actes") {
            for group in Act.Group.allCases { print("\(group.name) : \(Act.list(group).count)") }
            let missing = (Act.everything + Act.sliders).filter { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) == nil }.map { "\($0.id) (\($0.symbol))" } + Act.Group.allCases.map(\.symbol).filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
            print("dessins manquants : \(missing.isEmpty ? "aucun" : missing.joined(separator: ", "))")
            print("apps : \(PadModel.installed().count), sorties du son : \(Sound.outputs().map(\.name).joined(separator: ", ")), niveau du micro : \(Sound.gain().map { "\($0)" } ?? "non réglable")")
            print("Night Shift \(Switches.nightShiftOn.map { "\($0)" } ?? "absent"), True Tone \(Switches.trueToneOn.map { "\($0)" } ?? "absent"), Bluetooth autorisé \(CBCentralManager.authorization == .allowedAlways)")
            print("lettres : \(["a", "c", "f", "r", "t", "v", "z"].map { "\($0)=\(Letters.code($0) ?? -1)" }.joined(separator: " "))")
            let pad = PadModel()
            print("réglés : " + Place.all.filter { pad.act($0) != .none }.map { "\($0.key)=\(pad.act($0).name)" }.joined(separator: ", "))
            print("Accessibilité \(AXIsProcessTrusted())")
            for (session, tty) in Claudes.alive() { print("Claude \(session.pid) sur \(tty) → \(Claudes.owner(session.pid)?.localizedName ?? "INTROUVABLE")") }
            exit(0)
        }
        // AeroNotch --aimer-a-vide : l'aller-retour vers Spotify, sans toucher aux favoris.
        if args.contains("--aimer-a-vide") {
            let app = NSApplication.shared, start = Date()
            print("devant : \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")")
            Like.spotify(press: false) { answer in
                print("\(answer) en \(String(format: "%.2f", Date().timeIntervalSince(start))) s")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { print("devant : \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"), fenêtres rangées : \(NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").first.map { Windows.minimized($0.processIdentifier).count } ?? 0)"); exit(0) }
            }
            app.setActivationPolicy(.accessory); app.run()
        }
        // AeroNotch --interrompre PID : comme le bouton de la page Claude, puis dit s'il s'est arrêté.
        if let pid = value("--interrompre").flatMap(Int32.init) {
            let app = NSApplication.shared, claudes = Claudes()
            guard let (session, tty) = Claudes.alive().first(where: { $0.0.pid == pid }) else { print("aucun Claude de ce numéro"); exit(1) }
            print("avant : \(session.state)")
            claudes.stop(Claudes.Window(session: session, memory: 0, tty: tty, heavy: nil))
            for wait in [1.0, 3, 7] { DispatchQueue.main.asyncAfter(deadline: .now() + wait) { print("\(wait) s : \(Claudes.alive().first { $0.0.pid == pid }.map { "\($0.0.state)" } ?? "fermé"), \(claudes.stops[pid].map { "\($0)" } ?? "-")"); if wait == 7 { exit(0) } } }
            app.setActivationPolicy(.accessory); app.run()
        }
        // AeroNotch --ranger PID : range la fenêtre de ce programme dans chaque place, puis la remet.
        if let pid = value("--ranger").flatMap(Int32.init) {
            guard let window = Windows.window(of: pid) else { print("pas de fenêtre"); exit(1) }
            print("départ \(Windows.frame(window) ?? .zero)")
            for tile in Tile.allCases { let one = Windows.place(tile, window), there = Windows.frame(window) ?? .zero, two = Windows.place(tile, window); print("\(tile) \(one.map { "\($0)" } ?? "nil") \(there) puis \(two.map { "\($0)" } ?? "nil") \(Windows.frame(window) ?? .zero)") }
            exit(0)
        }
        // AeroNotch --lueur : la lueur du micro coupé, sans toucher au micro.
        // AeroNotch --sante : les mesures du moment, et les apps les plus gourmandes. N'alerte pas.
        if args.contains("--sante") {
            let h = Vitals.read(), loads = Vitals.loads(during: 2)
            print("puce \(h.chip.map { "\(Int($0)) °C" } ?? "inconnue"), disque \(freeText(h.free ?? 0)), mémoire niveau \(h.pressure), batterie \(h.percent ?? -1) %, \(h.plugged ? "branché" : "sur batterie")")
            for l in loads.sorted(by: { $0.watts > $1.watts }).prefix(5) { print("  \(l.name) : \(wattText(l.watts)), \(memoryText(l.memory))") }
            print("  la plus lourde : \(loads.max { $0.memory < $1.memory }.map { "\($0.name), \(memoryText($0.memory))" } ?? "aucune")")
            let names = ["thermometer.high", "memorychip.fill", "internaldrive.fill", "bolt.badge.clock.fill", "battery.25percent", "ear.trianglebadge.exclamationmark"].filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
            print("casque sans fil : \(Sound.readHeadphones().map { "volume \(Int(($0.volume * 100).rounded())) %, \($0.playing ? "du son passe" : "silence")" } ?? "aucun")")
            print("dessins manquants : \(names.isEmpty ? "aucun" : names.joined(separator: ", "))")
            exit(0)
        }
        // AeroNotch --appareils <fichier> : écrit ce qui est reconnu en ce moment, et la batterie de la sortie son.
        if let i = args.firstIndex(of: "--appareils"), args.count > i + 1 {
            let name = args.count > i + 2 ? args[i + 2] : ""
            try? (Devices.report() + "\nbatterie : \(Devices.level(name).map { "\(Int($0 * 100)) %" } ?? "inconnue")\n").write(toFile: args[i + 1], atomically: true, encoding: .utf8)
            exit(0)
        }
        // AeroNotch --convertir <fichiers> : essaie chaque conversion proposée, à côté des fichiers donnés.
        if let i = args.firstIndex(of: "--convertir") {
            Task {
                for path in args[(i + 1)...] {
                    let url = URL(fileURLWithPath: path)
                    for format in FileTools.targets(for: url) {
                        let start = Date()
                        do { let made = try await FileTools.convert(url, to: format) { _ in }; print(String(format: "✓ %@ → %@ : %@ (%.1f s)", url.lastPathComponent, format.label, made.lastPathComponent, Date().timeIntervalSince(start))) }
                        catch { print("✗ \(url.lastPathComponent) → \(format.label) : \(error.localizedDescription)") }
                    }
                }
                exit(0)
            }
            return
        }
        func value(_ name: String) -> String? { args.firstIndex(of: name).flatMap { args.count > $0 + 1 ? args[$0 + 1] : nil } }
        if args.contains("--show") {
            let files = args.firstIndex(of: "--fichiers").map { args[($0 + 1)...].prefix { !$0.hasPrefix("-") }.map { URL(fileURLWithPath: $0) } } ?? []
            Shelf.saving = false
            // --chrono <secondes>, --concentration <minutes>, --appareils-faux
            island.demo(stopwatch: value("--chrono").flatMap(Double.init), laps: args.contains("--tours"), focus: value("--concentration").flatMap(Double.init), held: ["WhatsApp", "Discord", "WhatsApp"],
                        cells: args.contains("--appareils-faux") ? [Cell(name: "MacBook", symbol: "laptopcomputer", level: 64, charging: true), Cell(name: "AirPods Pro", symbol: "airpods.pro", level: 71, parts: [.init(name: "G", level: 71), .init(name: "D", level: 88)]), Cell(name: "Logi M650", symbol: "computermouse.fill", level: 45), Cell(name: "Clavier", symbol: "keyboard.fill", level: 12)] : nil)
            island.model.pad.saving = false
            // --endroit topLeft, ou topLeft.thrice, bottom.twice
            if let text = value("--endroit") { if let place = Place(key: text) { island.model.pad.look(at: place) } else if let zone = Zone(rawValue: text) { island.model.pad.look(at: zone) } }
            // --famille sound : comme un clic sur cette famille, une fois la page ouverte.
            if let group = value("--famille").flatMap(Act.Group.init(rawValue:)) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [island] in island.model.pad.group = group } }
            if args.contains("--actes-depart") { island.model.pad.reset() }
            island.demo(page: Page(rawValue: value("--page") ?? "") ?? .music, files: files, minutes: value("--minuteur").flatMap(Double.init))
        }
        island.start()
        // --site <adresse> : comme une notification de ce site, reçue par Chrome.
        if value("--show") == "message", let host = value("--site") { island.demo(Message(id: "essai", app: "Google Chrome", title: "Camille", subtitle: host, body: "t’a envoyé un Snap", site: Site.find(app: "Google Chrome", subtitle: host, body: ""))) }
        else if value("--show") == "message", args.contains("--depuis-iphone") { island.demo(Message(id: "essai", app: value("--depuis-iphone") ?? "", title: "Camille", subtitle: "", body: "Tu viens ce soir ? On mange vers 20 h.", phone: true)) }
        else if value("--show") == "message" { island.demo(Message(id: "essai", app: "Messages", title: "Essai", subtitle: "", body: "Voici à quoi ressemble une notification quand elle arrive dans l’encoche, sur deux lignes au plus.")) }
        // --vitrine : un morceau et des Claude inventés, pour les images de la documentation.
        if args.contains("--vitrine") { island.stage() }
        if args.contains("--show") { island.demoClaudes() }
        // --iphone, --telephone : comme si le réseau venait de là.
        // --wifi : montre le réseau actuel et le teste pour de vrai. --page-test <adresse> : une autre page que celle d'Apple, pour imiter un réseau à connexion.
        if let page = value("--page-test").flatMap(URL.init(string:)) { Probe.page = page }
        if args.contains("--wifi") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [island] in island.demo(network: args.contains("--iphone") ? .apple : args.contains("--telephone") ? .other : .none) } }
        if args.contains("--branchements") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [island] in island.demo(arrivals: ["chargeur", "casque", "disque"].compactMap { Notice.samples[$0] }) } }
        // --halo <endroit> [--a 0.6] : l'effet d'un geste, figé. --gestes <secondes> : dit ce que le vrai trackpad ferait, sans rien faire.
        if let zone = value("--halo").flatMap(Zone.init(rawValue:)) {
            island.halo.frozen = true
            let act = value("--act").map { $0.hasPrefix("app:") ? Act(id: $0, name: ($0 as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: "")) : Act.find($0) } ?? island.model.pad.act(Place(zone, zone.isCorner ? .twice : .slide)), at = value("--a").flatMap(Double.init) ?? 0.6
            if zone.isCorner || act.kind == nil { island.halo.show(act, in: zone) }
            else { island.halo.show(Level(kind: act.kind ?? .volume, value: at, symbol: act.symbol, length: 214), at: 0.2 + at * 0.6, in: zone) }
        }
        if args.contains("--lueur") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [island] in island.glow.set(true) }; if let time = value("--lueur").flatMap(Double.init) { DispatchQueue.main.asyncAfter(deadline: .now() + time) { [island] in island.glow.set(false) } } }
        if args.contains("--parcours") { island.rehearse(from: value("--parcours").flatMap(Double.init) ?? 0) }
    }
    func applicationWillTerminate(_ notification: Notification) { island.stop() }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared, delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
