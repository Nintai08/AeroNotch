import AppKit
import NotchCore

/// Un niveau à montrer.
struct Level: Equatable {
    enum Kind: Equatable { case volume, brightness, keyboard, track, mic }
    let kind: Kind
    var value: Double
    var muted = false
    var symbol: String
    /// Un casque sans fil : la barre se réchauffe quand ça devient fort.
    var ears = false
    /// Le dessin de ce casque.
    var gear: String?
    /// Change à chaque appui au bout de la course : la barre fait un petit rebond.
    var bump = 0
    /// Un morceau : sa durée, en secondes.
    var length = 0.0
    var text: String { kind == .track ? clock(value * length) : "\(Int((value * 100).rounded()))" }
    var name: String { switch kind { case .volume: muted ? "Son coupé" : "Volume"; case .brightness: "Luminosité"; case .keyboard: "Lumière du clavier"; case .track: "Avancement du morceau"; case .mic: "Niveau du micro" } }
}

/// Les touches de volume et de luminosité. On les prend à la place de macOS, qui n'affiche alors pas sa bulle ;
/// si l'encoche ne peut rien montrer, on les lui laisse.
@MainActor
final class Levels {
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "niveaux") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "niveaux") }
    }
    /// Pour les essais : tout se passe pareil, mais rien n'est réglé.
    var dry = false
    var free: () -> Bool = { false }
    var onLevel: (Level) -> Void = { _ in }
    /// Le morceau en cours, et comment y avancer.
    var track: () -> Track? = { nil }, seek: (Double) -> Void = { _ in }
    private(set) var tapped = false

    private let sound: Sound
    private var tap: CFMachPort?, waiting: Timer?
    private var bumps = 0, dryVolume: Double?, dryLight: Double?
    init(sound: Sound) { self.sound = sound }

    func start() {
        // Le volume peut changer sans les touches : la tige des AirPods, le centre de contrôle.
        sound.onVolume = { [weak self] in guard let self, Self.on, self.free(), ProcessInfo.processInfo.systemUptime > self.deaf else { return }; self.show($0) }
        attach()
        if tap == nil { waiting = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.attach() } } }
    }
    private func attach() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let me = Unmanaged.passUnretained(self).toOpaque()
        // 14 : les touches spéciales seulement. Ce qui est tapé au clavier ne passe jamais ici.
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: 1 << 14, callback: { _, type, event, me in
            guard let me else { return Unmanaged.passUnretained(event) }
            let keep = MainActor.assumeIsolated { Unmanaged<Levels>.fromOpaque(me).takeUnretainedValue().handle(type, event) }
            return keep ? nil : Unmanaged.passUnretained(event)
        }, userInfo: me) else { return }
        tap = port; tapped = true
        waiting?.invalidate(); waiting = nil
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    /// Vrai si la touche est pour nous.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput { if let tap { CGEvent.tapEnable(tap: tap, enable: true) }; return false }
        // Un essai ne prend que ses propres touches : les vraies restent à l'app installée.
        if dry, event.getIntegerValueField(.eventSourceUnixProcessID) != Int64(getpid()) { return false }
        guard type.rawValue == 14, let press = NSEvent(cgEvent: event), press.subtype.rawValue == 8, let (key, down) = MediaKey.parse(press.data1) else { return false }
        let flags = press.modifierFlags.intersection([.option, .shift, .command, .control])
        // ⌥ seule ouvre les réglages, ⌘ change la recopie d'écran : ça reste à macOS.
        guard Self.on, free(), flags.isEmpty || flags == .shift || flags == [.option, .shift] else { return false }
        // Un essai avale toujours ses touches : elles ne doivent jamais atteindre le vrai son.
        return self.press(key, down: down, fine: flags == [.option, .shift]) || dry
    }
    func press(_ key: MediaKey, down: Bool, fine: Bool) -> Bool {
        if key.isVolume {
            guard sound.adjustable else { return false }
            guard down else { return true }
            if dry { dryPress(key, fine); return true }
            sound.press(key, fine: fine) { [weak self] in self?.show($0, pressed: key) }
        } else {
            guard let light = dry ? dryLight ?? Light.value : Light.value else { return false }
            guard down else { return true }
            let next = stepped(light, up: key == .brightnessUp, fine: fine)
            if dry { dryLight = next } else { Light.set(next) }
            if next == light { bumps += 1 }
            onLevel(Level(kind: .brightness, value: next, symbol: "sun.max.fill", bump: bumps))
        }
        return true
    }
    /// Pendant qu'on glisse, et juste après, le casque répète des valeurs arrondies : on ne les écoute pas.
    private var deaf = 0.0, ends: Double?
    /// La barre sous le doigt ou la souris.
    func slide(_ level: Level, to value: Double) { onLevel(apply(level, value)) }
    /// Où en est ce réglage ; nil s'il ne se règle pas (un écran HDMI n'a souvent pas de volume).
    func now(_ kind: Level.Kind) -> Level? {
        switch kind {
        case .volume:
            guard sound.adjustable, let v = Sound.volume() else { return nil }
            let value = dry ? dryVolume ?? 0.5 : v.muted ? 0 : v.value
            return Level(kind: .volume, value: value, muted: value < 0.001, symbol: value < 0.001 ? "speaker.slash.fill" : v.headphones ?? "speaker.wave.3.fill", ears: v.headphones != nil, gear: v.headphones)
        case .brightness: return (dry ? dryLight ?? Light.value : Light.value).map { Level(kind: .brightness, value: $0, symbol: "sun.max.fill") }
        case .keyboard: return (dry ? dryKeys ?? Keys.value : Keys.value).map { Level(kind: .keyboard, value: $0, symbol: "light.max") }
        case .track:
            guard let track = track(), track.controllable, track.duration > 1 else { return nil }
            return Level(kind: .track, value: track.position(at: Date().timeIntervalSince1970) / track.duration, symbol: "music.note", length: track.duration)
        case .mic: return (dry ? dryGain ?? Sound.gain() : Sound.gain()).map { Level(kind: .mic, value: $0, symbol: "mic.fill") }
        }
    }
    private var dryKeys: Double?, dryGain: Double?
    /// Chercher dans un morceau à chaque millimètre le ferait bégayer : cinq fois par seconde suffisent.
    private var goal: Double?, seeking = false
    private func go(_ seconds: Double) {
        goal = seconds
        guard !seeking else { return }
        seeking = true; hop()
    }
    private func hop() {
        guard let to = goal else { seeking = false; return }
        goal = nil; seek(to)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.hop() }
    }
    /// Règle pour de vrai, sans rien afficher, et rend le niveau obtenu.
    func apply(_ level: Level, _ value: Double) -> Level {
        let value = value < 0.008 ? 0 : value > 0.992 ? 1 : value
        var level = level
        level.value = value
        deaf = ProcessInfo.processInfo.systemUptime + 0.6
        switch level.kind {
        case .volume:
            if dry { dryVolume = value } else { sound.set(value) }
            level.muted = value < 0.001
            level.symbol = level.muted ? "speaker.slash.fill" : level.gear ?? "speaker.wave.3.fill"
        case .brightness: if dry { dryLight = value } else { Light.set(value) }
        case .keyboard: if dry { dryKeys = value } else { Keys.set(value) }
        case .track: if !dry { go(value * level.length) }
        case .mic: if dry { dryGain = value } else { sound.setGain(value) }
        }
        // Un petit cran sous le doigt, une fois, en arrivant au bout.
        if value == 0 || value == 1 { if ends != value { ends = value; NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) } } else { ends = nil }
        return level
    }
    private func dryPress(_ key: MediaKey, _ fine: Bool) {
        let old = dryVolume ?? 0.5, next = key == .mute ? old : stepped(old, up: key == .volumeUp, fine: fine)
        dryVolume = next
        show(Sound.Volume(value: next, muted: key == .mute, headphones: nil, before: old), pressed: key)
    }
    private func show(_ v: Sound.Volume, pressed key: MediaKey? = nil) {
        if let key, key != .mute, v.value == v.before { bumps += 1 }
        let silent = v.muted || v.value < 0.001
        onLevel(Level(kind: .volume, value: v.value, muted: silent, symbol: silent ? "speaker.slash.fill" : v.headphones ?? "speaker.wave.3.fill", ears: v.headphones != nil, gear: v.headphones, bump: bumps))
    }
}

/// La luminosité de l'écran du Mac (fonctions privées de macOS).
enum Light {
    nonisolated(unsafe) private static let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static func symbol<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
    private static let get = symbol("DisplayServicesGetBrightness", (@convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32).self)
    private static let put = symbol("DisplayServicesSetBrightness", (@convention(c) (UInt32, Float) -> Int32).self)
    private static var screen: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8), count: UInt32 = 0
        guard CGGetActiveDisplayList(8, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
    static var value: Double? {
        var v: Float = 0
        guard let screen, let get, put != nil, get(screen, &v) == 0 else { return nil }
        return Double(v)
    }
    static func set(_ value: Double) { if let screen, let put { _ = put(screen, Float(value)) } }
}
