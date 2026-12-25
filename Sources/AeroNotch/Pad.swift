import AppKit
import NotchCore

/// Lit les doigts posés sur le trackpad (MultitouchSupport, une bibliothèque privée de macOS). Rien n'est gardé :
/// chaque image passe dans la reconnaissance des gestes, puis disparaît.
final class Pad: @unchecked Sendable {
    static let shared = Pad()
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "gestes") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "gestes") }
    }
    @MainActor var onEvent: (Gestures.Event) -> Void = { _ in }
    /// Où est le doigt, seulement pendant que la page des raccourcis est ouverte.
    @MainActor var onFinger: (CGPoint?) -> Void = { _ in }

    private typealias Frame = @convention(c) (UnsafeRawPointer, UnsafeRawPointer?, Int32, Double, Int32) -> Int32
    nonisolated(unsafe) private static let library = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private static func symbol<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
    private static let list = symbol("MTDeviceCreateList", (@convention(c) () -> Unmanaged<CFArray>?).self)
    private static let register = symbol("MTRegisterContactFrameCallback", (@convention(c) (UnsafeRawPointer, Frame) -> Void).self)
    private static let forget = symbol("MTUnregisterContactFrameCallback", (@convention(c) (UnsafeRawPointer, Frame) -> Void).self)
    private static let begin = symbol("MTDeviceStart", (@convention(c) (UnsafeRawPointer, Int32) -> Int32).self)
    private static let end = symbol("MTDeviceStop", (@convention(c) (UnsafeRawPointer) -> Int32).self)
    private static let surface = symbol("MTDeviceGetSensorSurfaceDimensions", (@convention(c) (UnsafeRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32).self)
    private static let frame: Frame = { device, touches, count, time, _ in Pad.shared.read(device, touches, Int(count), time); return 0 }

    private let lock = NSLock()
    private var machines: [UnsafeRawPointer: Gestures] = [:], live: Set<Place> = [], watched = false
    private var devices: [AnyObject] = []

    /// Les endroits qui ont une action. Vide : le trackpad n'est même pas écouté.
    func listen(_ places: Set<Place>) {
        lock.withLock { live = places; for key in machines.keys { machines[key]?.live = places } }
        if places.isEmpty, !watched { stop() } else if devices.isEmpty { start() }
    }
    func watch(_ on: Bool) { lock.withLock { watched = on }; if on, devices.isEmpty { start() } else if !on, live.isEmpty { stop() } }

    func start() {
        stop()
        devices = Self.list?()?.takeRetainedValue() as? [AnyObject] ?? []
        for device in devices {
            let ref = UnsafeRawPointer(Unmanaged.passUnretained(device).toOpaque())
            var machine = Gestures(), w: Int32 = 0, h: Int32 = 0
            if Self.surface?(ref, &w, &h) == 0, w > 3000, h > 2000 { machine.width = Double(w) / 100; machine.height = Double(h) / 100 }
            machine.live = live
            lock.withLock { machines[ref] = machine }
            Self.register?(ref, Self.frame); _ = Self.begin?(ref, 0)
        }
    }
    func stop() {
        for device in devices { let ref = UnsafeRawPointer(Unmanaged.passUnretained(device).toOpaque()); Self.forget?(ref, Self.frame); _ = Self.end?(ref) }
        devices = []
        lock.withLock { machines = [:] }
    }
    /// Un trackpad sans fil arrivé ou parti, ou un réveil du Mac : on refait la liste.
    @MainActor func check(force: Bool = false) {
        guard !devices.isEmpty else { return }
        let count = (Self.list?()?.takeRetainedValue() as? [AnyObject])?.count ?? 0
        if force || count != devices.count { start() }
    }
    /// On a cliqué pour de vrai : ce n'était pas un geste.
    func clicked() {
        let events = lock.withLock { machines.keys.flatMap { machines[$0]?.cancel() ?? [] } }
        tell(events)
    }

    /// Sur le fil de MultitouchSupport, à chaque image (une centaine par seconde, et seulement doigts posés).
    private func read(_ device: UnsafeRawPointer, _ touches: UnsafeRawPointer?, _ count: Int, _ time: Double) {
        var fingers: [Finger] = []
        if let touches {
            for i in 0..<count {
                let t = touches + i * 96, state = t.load(fromByteOffset: 20, as: Int32.self)
                // 3 à 5 : le doigt touche. Avant et après, il ne fait que survoler.
                guard (3...5).contains(state) else { continue }
                fingers.append(Finger(id: t.load(fromByteOffset: 16, as: Int32.self), x: Double(t.load(fromByteOffset: 32, as: Float.self)), y: Double(t.load(fromByteOffset: 36, as: Float.self)), width: Double(t.load(fromByteOffset: 60, as: Float.self))))
            }
        }
        let (events, show, wait) = lock.withLock { () -> ([Gestures.Event], Bool, Int?) in
            let before = machines[device]?.waiting, out = machines[device]?.frame(fingers, now: time) ?? [], after = machines[device]?.waiting
            return (out, watched, after == before ? nil : after)
        }
        // Deux touches, et peut-être une troisième : on laisse passer le délai avant d'agir.
        if let wait {
            DispatchQueue.main.asyncAfter(deadline: .now() + Gestures.between + 0.02) {
                let events = self.lock.withLock { self.machines[device]?.expire(wait) ?? [] }
                if !events.isEmpty, !Self.typing(within: 0.4 + Gestures.between) { self.tell(events) }
            }
        }
        if show { let point = fingers.first.map { CGPoint(x: $0.x, y: $0.y) }; DispatchQueue.main.async { MainActor.assumeIsolated { self.onFinger(point) } } }
        guard !events.isEmpty else { return }
        // En pleine frappe, la main frôle le trackpad.
        if events.contains(where: { switch $0 { case .tap, .triple, .begin: true; default: false } }), Self.typing(within: 0.4) {
            _ = lock.withLock { machines[device]?.cancel() }
            return
        }
        tell(events)
    }
    /// Quand une touche a été pressée, jamais laquelle.
    private static func typing(within time: Double) -> Bool { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < time }
    private func tell(_ events: [Gestures.Event]) {
        guard !events.isEmpty else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { events.forEach(self.onEvent) } }
    }
}

/// Le pointeur ne bouge pas pendant qu'un doigt règle une barre au bord du trackpad.
@MainActor
enum Pointer {
    private static var place: CGPoint?, guardian: Timer?
    static func hold() {
        guard place == nil, let now = CGEvent(source: nil)?.location else { return }
        place = now
        CGAssociateMouseAndMouseCursorPosition(0)
        // Quoi qu'il arrive, il est rendu.
        guardian = Timer.scheduledTimer(withTimeInterval: 12, repeats: false) { _ in MainActor.assumeIsolated { release() } }
    }
    static func keep() { if let place, let now = CGEvent(source: nil)?.location, hypot(now.x - place.x, now.y - place.y) > 0.5 { CGWarpMouseCursorPosition(place) } }
    static func release() {
        guard place != nil else { return }
        keep(); place = nil; guardian?.invalidate(); guardian = nil
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
