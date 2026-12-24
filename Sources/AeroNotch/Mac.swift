import AppKit
import AudioToolbox
import CoreAudio
import IOKit.ps
import IOKit.pwr_mgt
import NotchCore

// Ce que l'encoche sait du Mac : batterie, casque, micro, bureaux, fond d'écran.

struct Notice: Equatable {
    enum Kind: Equatable { case power, device, timer, problem }
    /// Ce qui vient d'arriver, et donc sa couleur.
    enum Arrival: Equatable { case charger, plugged, wireless, screen, network, hotspot, warning, danger }
    /// Le test d'une connexion.
    struct Net: Equatable { var mbps: Double?; var ping: Int?; var isPublic: Bool?; var share = Share.none; var testing = false }
    var id = UUID()
    let kind: Kind
    var symbol, title, value: String
    var level: Double?          // batterie, 0…1
    var action: String?         // le bouton d'une alerte
    var net: Net?
    var arrival: Arrival?
    var wide: Bool { kind != .power || arrival != nil }
    var rgb: RGB {
        switch arrival {
        case .charger: RGB(0.33, 0.90, 0.46)
        case .plugged: RGB(0.30, 0.82, 0.86)
        case .wireless: RGB(0.36, 0.62, 1)
        case .screen: RGB(0.70, 0.55, 1)
        case .network: RGB(0.26, 0.74, 1)
        case .hotspot: RGB(0.38, 0.93, 0.70)
        case .warning: RGB(1, 0.66, 0.26)
        case .danger: RGB(1, 0.42, 0.33)
        case nil: RGB(0.09, 0.09, 0.10)
        }
    }
}

// MARK: - Batterie

@MainActor
final class Battery {
    struct State: Equatable { var level: Int; var plugged, charging: Bool }
    var onNotice: (Notice) -> Void = { _ in }
    private(set) var state = Battery.read()

    func start() {
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated { Unmanaged<Battery>.fromOpaque(context).takeUnretainedValue().changed() }
        }, me)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
    private func changed() {
        let old = state
        state = Battery.read()
        guard let old, let state else { return }
        if state.plugged != old.plugged { onNotice(Battery.notice(state)) }
        else if !state.plugged, [20, 10, 5].contains(where: { old.level > $0 && state.level <= $0 }) { onNotice(Battery.notice(state)) }
    }
    static func notice(_ s: State) -> Notice {
        if s.plugged { return Notice(kind: .power, symbol: "bolt.fill", title: s.level >= 100 ? "Chargé" : "En charge", value: watts.map { "Chargeur \($0) W" } ?? "Branché", level: Double(s.level) / 100, arrival: .charger) }
        let title = s.level <= 20 ? "Faible" : "Batterie"
        return Notice(kind: .power, symbol: "battery.50percent", title: title, value: "\(s.level) %", level: Double(s.level) / 100)
    }
    /// La puissance du chargeur, connue une fraction de seconde après le branchement.
    static var watts: Int? { ((IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any])?["Watts"] as? Int).flatMap { $0 > 0 ? $0 : nil } }
    nonisolated static func read() -> State? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any], d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let now = d[kIOPSCurrentCapacityKey] as? Int, let full = d[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return State(level: Int((Double(now) / Double(full) * 100).rounded()), plugged: d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue, charging: d[kIOPSIsChargingKey] as? Bool ?? false)
        }
        return nil
    }
}

// MARK: - Son

/// Toujours hors du fil principal : Core Audio peut bloquer longtemps à la sortie de veille.
final class Sound: @unchecked Sendable {
    let queue = DispatchQueue(label: "fr.alexismarx.aeronotch.son", qos: .utility)
    var onOutput: @MainActor (String) -> Void = { _ in }
    /// Les appareils de son branchés pour de vrai, chaque fois que la liste change.
    var onDevices: @MainActor ([Gear]) -> Void = { _ in }
    struct Gear: Equatable, Sendable { let name: String; let way: Gadget.Way }
    private var output: AudioDeviceID = 0

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static func get<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, _ start: T) -> T? {
        var where_ = address(selector, scope), value = start, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &where_, 0, nil, &size, &value) == noErr ? value : nil
    }
    private static func device(_ selector: AudioObjectPropertySelector) -> AudioDeviceID { get(AudioObjectID(kAudioObjectSystemObject), selector, kAudioObjectPropertyScopeGlobal, AudioDeviceID(0)) ?? 0 }
    private static func name(_ device: AudioDeviceID) -> String { text(device, kAudioObjectPropertyName) }
    private static func text(_ device: AudioDeviceID, _ what: AudioObjectPropertySelector) -> String {
        var where_ = address(what), size = UInt32(MemoryLayout<CFString?>.size), value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(device, &where_, 0, nil, &size, &value) == noErr, let value else { return "" }
        return value.takeRetainedValue() as String
    }

    func start() {
        queue.async { [self] in
            output = Self.device(kAudioHardwarePropertyDefaultOutputDevice)
            follow(output)
            var where_ = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &where_, queue) { [weak self] _, _ in self?.outputChanged() }
            where_ = Self.address(kAudioHardwarePropertyDevices)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &where_, queue) { [weak self] _, _ in self?.tellDevices() }
            tellDevices()
            followMic()
            where_ = Self.address(kAudioHardwarePropertyDefaultInputDevice)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &where_, queue) { [weak self] _, _ in self?.followMic() }
        }
    }
    private func tellDevices() { let list = Self.gear(); DispatchQueue.main.async { MainActor.assumeIsolated { self.onDevices(list) } } }
    static func gear() -> [Gear] {
        var where_ = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &where_, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &where_, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            switch get(id, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0 {
            case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: return Gear(name: name(id), way: .wireless)
            case kAudioDeviceTransportTypeUSB: return Gear(name: name(id), way: .usb)
            // La prise casque se présente comme un appareil de plus, fabriqué par le Mac.
            case kAudioDeviceTransportTypeBuiltIn: return text(id, kAudioDevicePropertyDeviceUID).contains("Headphone") ? Gear(name: "Casque filaire", way: .audio) : nil
            default: return nil
            }
        }
    }
    private func outputChanged() {
        let new = Self.device(kAudioHardwarePropertyDefaultOutputDevice)
        guard new != output, new != 0 else { return }
        output = new
        follow(new)
        // Seulement le sans-fil : c'est lui qui se connecte tout seul.
        let kind = Self.get(new, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0
        guard kind == kAudioDeviceTransportTypeBluetooth || kind == kAudioDeviceTransportTypeBluetoothLE else { return }
        let name = Self.name(new)
        DispatchQueue.main.async { MainActor.assumeIsolated { self.onOutput(name) } }
    }

    /// Les programmes dont le son sort en ce moment.
    func playing(_ done: @escaping @MainActor ([pid_t]) -> Void) {
        queue.async {
            var where_ = Self.address(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
            let system = AudioObjectID(kAudioObjectSystemObject)
            var pids: [pid_t] = []
            if AudioObjectGetPropertyDataSize(system, &where_, 0, nil, &size) == noErr, size > 0 {
                var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
                if AudioObjectGetPropertyData(system, &where_, 0, nil, &size, &objects) == noErr {
                    for object in objects where Self.get(object, kAudioProcessPropertyIsRunningOutput, kAudioObjectPropertyScopeGlobal, UInt32(0)) == 1 {
                        if let pid = Self.get(object, kAudioProcessPropertyPID, kAudioObjectPropertyScopeGlobal, pid_t(0)), pid > 0 { pids.append(pid) }
                    }
                }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { done(pids) } }
        }
    }

    // Le volume
    struct Volume: Equatable, Sendable {
        var value: Double, muted: Bool
        /// Le dessin du casque sans fil, s'il y en a un.
        var headphones: String?
        var before: Double
    }
    /// Le volume a changé tout seul : tige des AirPods, centre de contrôle, une app.
    var onVolume: @MainActor (Volume) -> Void = { _ in }
    /// La sortie actuelle se règle. Un écran HDMI, souvent, non : ses touches restent à macOS.
    @MainActor private(set) var adjustable = false
    private var followed: AudioDeviceID = 0, heard: Volume?, quietUntil = 0.0, silenced: Double?
    private lazy var volumeBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.volumeChanged() }
    private static let volumeKey = kAudioHardwareServiceDeviceProperty_VirtualMainVolume, outSide = kAudioDevicePropertyScopeOutput

    private static func canSet(_ id: AudioDeviceID, _ what: AudioObjectPropertySelector) -> Bool {
        var where_ = address(what, outSide), can = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(id, &where_, &can) == noErr && can.boolValue
    }
    private static func set<T>(_ id: AudioDeviceID, _ what: AudioObjectPropertySelector, _ value: T) {
        var where_ = address(what, outSide), value = value
        AudioObjectSetPropertyData(id, &where_, 0, nil, UInt32(MemoryLayout<T>.size), &value)
    }
    static func volume(_ id: AudioDeviceID = device(kAudioHardwarePropertyDefaultOutputDevice)) -> Volume? {
        guard let value = get(id, volumeKey, outSide, Float32(0)) else { return nil }
        let kind = get(id, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0, symbol = Gadget.symbol(name(id), .audio)
        let worn = (kind == kAudioDeviceTransportTypeBluetooth || kind == kAudioDeviceTransportTypeBluetoothLE) && symbol != "hifispeaker.fill"
        return Volume(value: Double(value), muted: get(id, kAudioDevicePropertyMute, outSide, UInt32(0)) == 1, headphones: worn ? symbol : nil, before: Double(value))
    }
    /// Suit la sortie du son actuelle. Sur la file du son.
    private func follow(_ id: AudioDeviceID) {
        for what in [Self.volumeKey, kAudioDevicePropertyMute] {
            var where_ = Self.address(what, Self.outSide)
            if followed != 0 { AudioObjectRemovePropertyListenerBlock(followed, &where_, queue, volumeBlock) }
            AudioObjectAddPropertyListenerBlock(id, &where_, queue, volumeBlock)
        }
        followed = id; silenced = nil
        heard = Self.volume(id)
        // Un casque qui arrive règle son volume tout seul : ce n'est pas un geste.
        quietUntil = ProcessInfo.processInfo.systemUptime + 1.5
        let can = heard != nil && Self.canSet(id, Self.volumeKey)
        DispatchQueue.main.async { MainActor.assumeIsolated { self.adjustable = can } }
    }
    private func volumeChanged() {
        guard var now = Self.volume(followed) else { return }
        if let heard { if abs(heard.value - now.value) < 0.01, heard.muted == now.muted { return }; now.before = heard.value }
        heard = now
        guard ProcessInfo.processInfo.systemUptime > quietUntil else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { self.onVolume(now) } }
    }
    func press(_ key: MediaKey, fine: Bool, _ done: @escaping @MainActor (Volume) -> Void) {
        queue.async { [self] in
            let id = followed
            guard var v = Self.volume(id) else { return }
            if key == .mute {
                if Self.canSet(id, kAudioDevicePropertyMute) { v.muted.toggle(); Self.set(id, kAudioDevicePropertyMute, UInt32(v.muted ? 1 : 0)) }
                // Sans interrupteur, couper revient à tout baisser, puis à rendre le volume.
                else if v.value > 0 { silenced = v.value; v.value = 0; Self.set(id, Self.volumeKey, Float32(0)) }
                else { v.value = silenced ?? 0.25; silenced = nil; Self.set(id, Self.volumeKey, Float32(v.value)) }
            } else {
                v.value = stepped(v.value, up: key == .volumeUp, fine: fine)
                if v.muted { v.muted = false; Self.set(id, kAudioDevicePropertyMute, UInt32(0)) }
                Self.set(id, Self.volumeKey, Float32(v.value))
            }
            heard = v
            let shown = v
            DispatchQueue.main.async { MainActor.assumeIsolated { done(shown) } }
        }
    }

    @MainActor private var goal: Double?, setting = false
    /// Un volume précis, sous le doigt. Les demandes trop rapprochées se fondent en une seule : un casque sans fil met du temps à répondre.
    @MainActor func set(_ value: Double) {
        goal = value
        guard !setting else { return }
        setting = true
        step()
    }
    @MainActor private func step() {
        guard let value = goal else { setting = false; return }
        goal = nil
        queue.async { [self] in
            if var v = Self.volume(followed) {
                if v.muted, value > 0 { v.muted = false; Self.set(followed, kAudioDevicePropertyMute, UInt32(0)) }
                v.value = value; silenced = nil
                Self.set(followed, Self.volumeKey, Float32(value))
                heard = v
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { self.step() } }
        }
    }

    // Le casque
    /// Le volume d'un casque sans fil, et si du son y passe. nil : haut-parleurs, enceinte, ou volume inconnu.
    func headphones(_ done: @escaping @MainActor ((volume: Double, playing: Bool)?) -> Void) {
        queue.async { let heard = Self.readHeadphones(); DispatchQueue.main.async { MainActor.assumeIsolated { done(heard) } } }
    }
    static func readHeadphones() -> (volume: Double, playing: Bool)? {
        let out = device(kAudioHardwarePropertyDefaultOutputDevice), side = kAudioDevicePropertyScopeOutput
        let kind = get(out, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0
        guard kind == kAudioDeviceTransportTypeBluetooth || kind == kAudioDeviceTransportTypeBluetoothLE, Gadget.symbol(name(out), .audio) != "hifispeaker.fill",
              let volume = get(out, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, side, Float32(0)) else { return nil }
        let quiet = get(out, kAudioDevicePropertyMute, side, UInt32(0)) == 1
        return (quiet ? 0 : Double(volume), get(out, kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeGlobal, UInt32(0)) == 1)
    }
    /// Baisse en douceur, et seulement si c'est encore plus fort que demandé.
    func lower(to target: Double) {
        queue.async {
            let out = Self.device(kAudioHardwarePropertyDefaultOutputDevice)
            guard let start = Self.readHeadphones()?.volume, start > target else { return }
            var where_ = Self.address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput)
            for step in 1...10 {
                var value = Float32(start + (target - start) * Double(step) / 10)
                AudioObjectSetPropertyData(out, &where_, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
                Thread.sleep(forTimeInterval: 0.05)
            }
        }
    }

    // Le micro
    /// Le micro vient d'être coupé ou rouvert, par nous ou par une autre app. nil : il ne se coupe pas.
    var onMic: @MainActor (Bool?) -> Void = { _ in }
    private var mic: AudioDeviceID = 0, told: Bool??
    private lazy var micBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.tellMic() }
    private static let inSide = kAudioDevicePropertyScopeInput
    /// Suit le micro actuel : on ne lit que ses réglages, jamais ce qu'il entend.
    private func followMic() {
        let new = Self.device(kAudioHardwarePropertyDefaultInputDevice)
        if new != mic {
            for what in [kAudioDevicePropertyMute, kAudioDevicePropertyVolumeScalar] {
                var where_ = Self.address(what, Self.inSide)
                if mic != 0 { AudioObjectRemovePropertyListenerBlock(mic, &where_, queue, micBlock) }
                if new != 0 { AudioObjectAddPropertyListenerBlock(new, &where_, queue, micBlock) }
            }
            mic = new
        }
        tellMic()
    }
    private func tellMic() {
        let now = readMuted()
        guard told != .some(now) else { return }
        told = .some(now)
        DispatchQueue.main.async { MainActor.assumeIsolated { self.onMic(now) } }
    }
    /// Une app écoute le micro en ce moment : un appel, un enregistrement.
    func micUsed(_ done: @escaping @MainActor (Bool) -> Void) {
        queue.async { [self] in let used = Self.get(mic, kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeGlobal, UInt32(0)) == 1; DispatchQueue.main.async { MainActor.assumeIsolated { done(used) } } }
    }
    /// Le niveau du micro, de 0 à 1 ; nil s'il ne se règle pas.
    static func gain() -> Double? {
        let mic = device(kAudioHardwarePropertyDefaultInputDevice)
        var where_ = address(kAudioDevicePropertyVolumeScalar, inSide), can = DarwinBoolean(false)
        guard mic != 0, AudioObjectIsPropertySettable(mic, &where_, &can) == noErr, can.boolValue else { return nil }
        return get(mic, kAudioDevicePropertyVolumeScalar, inSide, Float32(0)).map(Double.init)
    }
    func setGain(_ value: Double) {
        queue.async {
            var where_ = Self.address(kAudioDevicePropertyVolumeScalar, Self.inSide), value = Float32(value)
            AudioObjectSetPropertyData(Self.device(kAudioHardwarePropertyDefaultInputDevice), &where_, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
        }
    }

    // La sortie du son
    /// Les sorties qu'on peut choisir, sans celles que fabriquent les logiciels.
    static func outputs() -> [(id: AudioDeviceID, name: String)] {
        var where_ = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &where_, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &where_, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.filter { id in
            var streams = address(kAudioDevicePropertyStreams, outSide), room: UInt32 = 0
            let kind = get(id, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0
            return AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &room) == noErr && room > 0 && ![kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeAutoAggregate].contains(kind)
        }.map { ($0, name($0)) }
    }
    /// Passe à la sortie suivante et donne son nom ; nil s'il n'y en a qu'une.
    func nextOutput(_ done: @escaping @MainActor (String?) -> Void) {
        queue.async {
            let all = Self.outputs(), now = Self.device(kAudioHardwarePropertyDefaultOutputDevice)
            var chosen: String?
            if all.count > 1 {
                let next = all[((all.firstIndex { $0.id == now } ?? -1) + 1) % all.count]
                var where_ = Self.address(kAudioHardwarePropertyDefaultOutputDevice), id = next.id
                if AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &where_, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &id) == noErr { chosen = next.name }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { done(chosen) } }
        }
    }
    private func readMuted() -> Bool? {
        let mic = Self.device(kAudioHardwarePropertyDefaultInputDevice)
        guard mic != 0 else { return nil }
        if let mute = Self.get(mic, kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput, UInt32(0)) { return mute == 1 }
        return Self.get(mic, kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyScopeInput, Float32(0)).map { $0 < 0.001 }
    }
    /// nil : pas de micro, ou un micro qui ne se coupe pas.
    func muted(_ done: @escaping @MainActor (Bool?) -> Void) {
        queue.async { let value = self.readMuted(); DispatchQueue.main.async { MainActor.assumeIsolated { done(value) } } }
    }
    func setMuted(_ mute: Bool, _ done: @escaping @MainActor (Bool?) -> Void) {
        queue.async { [self] in
            let mic = Self.device(kAudioHardwarePropertyDefaultInputDevice)
            var where_ = Self.address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput), can = DarwinBoolean(false)
            if AudioObjectIsPropertySettable(mic, &where_, &can) == noErr, can.boolValue {
                var value: UInt32 = mute ? 1 : 0
                AudioObjectSetPropertyData(mic, &where_, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
            } else {
                // Certains micros n'ont pas d'interrupteur : on baisse leur niveau, et on le rend ensuite.
                where_ = Self.address(kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyScopeInput)
                let store = UserDefaults.standard
                if mute, let now = Self.get(mic, kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyScopeInput, Float32(0)), now > 0 { store.set(now, forKey: "micLevel") }
                var value: Float32 = mute ? 0 : max(0.3, store.object(forKey: "micLevel") as? Float32 ?? 0.75)
                AudioObjectSetPropertyData(mic, &where_, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
            }
            let value = readMuted()
            DispatchQueue.main.async { MainActor.assumeIsolated { done(value) } }
        }
    }
}

// MARK: - Bureaux (fonctions privées de macOS)

enum Spaces {
    private static let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
    private static func symbol<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
    private static let connection = symbol("SLSMainConnectionID", (@convention(c) () -> Int32).self)?() ?? 0
    private static let active = symbol("SLSGetActiveSpace", (@convention(c) (Int32) -> UInt64).self)
    private static let type = symbol("SLSSpaceGetType", (@convention(c) (Int32, UInt64) -> Int32).self)
    private static let send = symbol("SLSSpaceAddWindowsAndRemoveFromSpaces", (@convention(c) (Int32, UInt64, CFArray, Int32) -> Int32).self)
    private static let theme = symbol("SLSSetAppearanceThemeLegacy", (@convention(c) (Bool) -> Void).self)

    static var current: UInt64 { active?(connection) ?? 0 }
    static func isFullScreen(_ space: UInt64) -> Bool { type?(connection, space) == 4 }
    private static let list = symbol("SLSCopyManagedDisplaySpaces", (@convention(c) (Int32) -> Unmanaged<CFArray>?).self)
    /// Les bureaux ordinaires (pas les pleins écrans) : numéro et nom interne.
    static var desktops: [(id: UInt64, uuid: String)] {
        let screens = list?(connection)?.takeRetainedValue() as? [[String: Any]] ?? []
        return screens.flatMap { $0["Spaces"] as? [[String: Any]] ?? [] }.compactMap { space in
            guard (space["type"] as? Int) == 0, let id = (space["id64"] as? NSNumber)?.uint64Value, let uuid = space["uuid"] as? String else { return nil }
            return (id, uuid)
        }
    }
    static func attach(_ window: NSWindow, to space: UInt64) { _ = send?(connection, space, [window.windowNumber] as CFArray, 7) }
    static func setDark(_ dark: Bool) { theme?(dark) }

    /// Un calque au-dessus des bureaux et des pleins écrans, mais sous l'écran verrouillé :
    /// l'encoche ne bouge pas quand on glisse d'un bureau à l'autre.
    private static let layer: UInt64 = {
        guard let create = symbol("SLSSpaceCreate", (@convention(c) (Int32, Int32, Int32) -> Int32).self),
              let level = symbol("SLSSpaceSetAbsoluteLevel", (@convention(c) (Int32, Int32, Int32) -> Int32).self),
              let show = symbol("SLSShowSpaces", (@convention(c) (Int32, CFArray) -> Int32).self) else { return 0 }
        let id = create(connection, 1, 0)
        guard id != 0 else { return 0 }
        _ = level(connection, id, 1)
        _ = show(connection, [id] as CFArray)
        return UInt64(id)
    }()
    static func float(_ window: NSWindow) {
        window.orderFrontRegardless()
        if layer != 0 { attach(window, to: layer) }
    }
}

@MainActor
enum Screen {
    /// L'écran qui a une encoche.
    static var notched: NSScreen? { NSScreen.screens.first { $0.safeAreaInsets.top > 0 && $0.auxiliaryTopLeftArea != nil } }

    /// L'app devant couvre tout l'écran, encoche comprise : un jeu, ou une vidéo.
    /// Seulement elle : l'outil qui filme l'écran pose aussi une fenêtre sur tout, et l'encoche doit rester.
    static func covered(_ screen: NSScreen) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication, front.activationPolicy == .regular, front.bundleIdentifier != "com.apple.finder" else { return false }
        let frame = screen.frame
        for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [] {
            guard let layer = w[kCGWindowLayer as String] as? Int, layer >= 0, layer != 24, layer < 500, (w[kCGWindowOwnerPID as String] as? pid_t) == front.processIdentifier,
                  (w[kCGWindowAlpha as String] as? Double ?? 0) > 0.9, let b = w[kCGWindowBounds as String] as? [String: Double],
                  let width = b["Width"], let height = b["Height"], let x = b["X"], let y = b["Y"] else { continue }
            if x <= 0, y <= 0, width >= frame.width, height >= frame.height { return true }
        }
        return false
    }

    /// Un jeu en plein écran : le trackpad est à lui. Une vidéo dans un navigateur ou un lecteur ne compte pas.
    static func gaming() -> Bool {
        guard let screen = notched ?? NSScreen.main, covered(screen) else { return false }
        let players = ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser", "com.brave.Browser", "com.microsoft.edgemac", "com.apple.QuickTimePlayerX", "com.apple.TV", "org.videolan.vlc", "com.colliderli.iina"]
        let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        return !(players.contains { id.hasPrefix($0) } && playsVideo())
    }

    /// L'app devant empêche l'écran de s'éteindre : elle passe une vidéo.
    static func playsVideo() -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication, let id = front.bundleIdentifier else { return false }
        var raw: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess, let all = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        for (pid, list) in all {
            let owner = NSRunningApplication(processIdentifier: pid.int32Value)?.bundleIdentifier ?? ""
            guard pid.int32Value == front.processIdentifier || owner.hasPrefix(id) || (id == "com.apple.Safari" && owner.hasPrefix("com.apple.WebKit")) else { continue }
            if list.contains(where: { ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"].contains($0[kIOPMAssertionTypeKey as String] as? String ?? "") }) { return true }
        }
        return false
    }

    /// Chaque bureau a son fond, et un plein écran en a un aussi, que personne ne voit : c'est celui du bureau qu'on veut.
    /// macOS les range dans un fichier de réglages ; relu seulement quand il change.
    static func wallpaper(desktop uuid: String?, screen: NSScreen) -> URL? {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
        let date = (try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date) ?? .distantPast
        if store?.date != date {
            store = (date, (try? Data(contentsOf: file)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] } ?? [:])
        }
        func image(_ place: Any?) -> URL? {
            guard let place = place as? [String: Any], let desktop = (place["Desktop"] ?? place["Linked"]) as? [String: Any], let content = desktop["Content"] as? [String: Any],
                  let choice = (content["Choices"] as? [[String: Any]])?.first, let data = choice["Configuration"] as? Data,
                  let settings = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                  let text = (settings["url"] as? [String: Any])?["relative"] as? String, let url = URL(string: text), FileManager.default.fileExists(atPath: url.path) else { return nil }
            return url
        }
        let space = uuid.flatMap { (store?.plist["Spaces"] as? [String: Any])?[$0] as? [String: Any] }
        return image((space?["Displays"] as? [String: Any])?.values.first) ?? image(space?["Default"]) ?? image(store?.plist["SystemDefault"]) ?? NSWorkspace.shared.desktopImageURL(for: screen)
    }
    private static var store: (date: Date, plist: [String: Any])?

    /// Le haut d'un fond d'écran, découpé comme macOS l'affiche.
    static func strip(of url: URL, _ screen: NSScreen, height: CGFloat, dark: Bool) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        let scale = screen.backingScaleFactor, full = CGSize(width: screen.frame.width * scale, height: screen.frame.height * scale)
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index(source, dark: dark), [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                                              kCGImageSourceThumbnailMaxPixelSize: Int(max(full.width, full.height) * 1.6)] as CFDictionary) else { return nil }
        let ratio = max(full.width / CGFloat(image.width), full.height / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * ratio, height: CGFloat(image.height) * ratio), strip = height * scale
        guard let context = CGContext(data: nil, width: Int(full.width), height: Int(strip), bitsPerComponent: 8, bytesPerRow: 0, space: image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.displayP3)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (full.width - size.width) / 2, y: strip - full.height + (full.height - size.height) / 2, width: size.width, height: size.height))
        return context.makeImage()
    }
    /// Les fonds clair/sombre rangent leurs deux images dans un même fichier, avec un petit index.
    private static func index(_ source: CGImageSource, dark: Bool) -> Int {
        let count = CGImageSourceGetCount(source)
        guard count > 1, let meta = CGImageSourceCopyMetadataAtIndex(source, 0, nil),
              let text = CGImageMetadataCopyStringValueWithPath(meta, nil, "apple_desktop:apr" as CFString) as String?, let data = Data(base64Encoded: text),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any], let found = plist[dark ? "d" : "l"] as? Int, found < count else { return 0 }
        return found
    }
}
