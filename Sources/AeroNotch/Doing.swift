import AppKit
import Carbon
import CoreBluetooth
import CoreWLAN
import IOKit.pwr_mgt
import Vision
import NotchCore

// Ce que les raccourcis savent faire : ranger les fenêtres, taper une touche, allumer ou éteindre une fonction du Mac.

// MARK: - Les fenêtres des autres apps (autorisation Accessibilité)

@MainActor
enum Windows {
    private static func read(_ element: AXUIElement, _ name: String) -> CFTypeRef? { var value: CFTypeRef?; return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil }
    private static func write(_ element: AXUIElement, _ name: String, _ value: CFTypeRef) -> Bool { AXUIElementSetAttributeValue(element, name as CFString, value) == .success }
    /// La fenêtre dont on se sert.
    static var front: AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return nil }
        return window(of: app.processIdentifier)
    }
    static func window(of pid: pid_t) -> AXUIElement? {
        let element = AXUIElementCreateApplication(pid)
        // Une app plantée ne doit pas retenir l'encoche.
        AXUIElementSetMessagingTimeout(element, 0.6)
        guard let found = read(element, kAXFocusedWindowAttribute) ?? read(element, kAXMainWindowAttribute) ?? (read(element, kAXWindowsAttribute) as? [AXUIElement])?.first, CFGetTypeID(found) == AXUIElementGetTypeID() else { return nil }
        let window = found as! AXUIElement
        AXUIElementSetMessagingTimeout(window, 0.6)
        return window
    }
    static func frame(_ window: AXUIElement) -> CGRect? {
        guard let p = read(window, kAXPositionAttribute), let s = read(window, kAXSizeAttribute), CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var at = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &at), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: at, size: size)
    }
    private static func move(_ window: AXUIElement, to r: CGRect) {
        var at = r.origin, size = r.size
        guard let p = AXValueCreate(.cgPoint, &at), let s = AXValueCreate(.cgSize, &size) else { return }
        // Deux fois la taille : la première peut être limitée par l'ancienne place.
        _ = write(window, kAXSizeAttribute, s); _ = write(window, kAXPositionAttribute, p); _ = write(window, kAXSizeAttribute, s)
    }
    private static var last: (window: AXUIElement, tile: Tile, before: CGRect, after: CGRect)?
    /// Range la fenêtre. Le même geste une deuxième fois la remet comme elle était. nil : il n'y a rien à ranger.
    static func place(_ tile: Tile, _ given: AXUIElement? = nil) -> Bool? {
        guard let window = given ?? front, let now = frame(window) else { return nil }
        if let l = last, CFEqual(l.window, window), l.tile == tile, abs(l.after.midX - now.midX) < 3, abs(l.after.midY - now.midY) < 3, abs(l.after.width - now.width) < 3 {
            move(window, to: l.before); last = nil
            return false
        }
        // L'Accessibilité compte depuis le haut du premier écran, AppKit depuis le bas.
        let top = NSScreen.screens.first?.frame.height ?? 0
        let areas = NSScreen.screens.map { s in (all: flipped(s.frame, top), free: flipped(s.visibleFrame, top)) }
        guard let area = areas.first(where: { $0.all.contains(CGPoint(x: now.midX, y: now.midY)) }) ?? areas.first else { return nil }
        move(window, to: tile.frame(of: now, in: area.free))
        last = (window, tile, now, frame(window) ?? now)
        return true
    }
    private static func flipped(_ r: CGRect, _ top: CGFloat) -> CGRect { CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height) }
    /// Vrai : elle est maintenant en plein écran.
    static func fullScreen() -> Bool? {
        guard let window = front, let now = read(window, "AXFullScreen") as? Bool, write(window, "AXFullScreen", (!now) as CFBoolean) else { return nil }
        return !now
    }
    static func minimize() -> Bool { front.map { write($0, kAXMinimizedAttribute, kCFBooleanTrue) } ?? false }
    /// Les fenêtres de cette app rangées dans le Dock.
    static func minimized(_ pid: pid_t) -> [AXUIElement] {
        let element = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(element, 0.6)
        return (read(element, kAXWindowsAttribute) as? [AXUIElement] ?? []).filter { read($0, kAXMinimizedAttribute) as? Bool == true }
    }
    static func minimize(_ window: AXUIElement, _ on: Bool) { _ = write(window, kAXMinimizedAttribute, on as CFBoolean) }
    static func close() -> Bool {
        guard let window = front, let button = read(window, kAXCloseButtonAttribute), CFGetTypeID(button) == AXUIElementGetTypeID() else { return false }
        return AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString) == .success
    }
    /// Une icône de macOS en haut à droite : l'heure ouvre les notifications.
    static func pressExtra(_ id: String) -> Bool {
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.controlcenter") {
            let element = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(element, 0.6)
            guard let bar = read(element, kAXExtrasMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { continue }
            for item in read(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] ?? [] where read(item, "AXIdentifier") as? String == id {
                return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
            }
        }
        return false
    }
}

/// L'app d'avant, celle où ⌘⇥ ramènerait.
@MainActor
final class Recents {
    static let shared = Recents()
    private var order: [pid_t] = []
    func start() {
        if let now = NSWorkspace.shared.frontmostApplication { order = [now.processIdentifier] }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, app.activationPolicy == .regular else { return }
            let pid = app.processIdentifier
            MainActor.assumeIsolated { self?.order.removeAll { $0 == pid }; self?.order.insert(pid, at: 0); self?.order = Array(self?.order.prefix(12) ?? []) }
        }
    }
    var previous: NSRunningApplication? {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        return order.lazy.filter { $0 != front }.compactMap { NSRunningApplication(processIdentifier: $0) }.first { !$0.isTerminated }
    }
}

// MARK: - Les touches

/// Où est chaque lettre sur le clavier choisi.
enum Letters {
    static func code(_ letter: String) -> Int? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(), let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes -> Int? in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            for code in 0..<51 {
                var dead: UInt32 = 0, count = 0, text = [UniChar](repeating: 0, count: 4)
                guard UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &count, &text) == noErr, count > 0 else { continue }
                if String(utf16CodeUnits: text, count: count).lowercased() == letter { return code }
            }
            return nil
        }
    }
}

// MARK: - Ce qui s'allume et s'éteint

@MainActor
enum Switches {
    /// Chacun rend le nouvel état, ou nil si le Mac n'a pas cette fonction.
    private static let brightness = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
    private static func client(_ name: String) -> NSObject? { _ = brightness; return (NSClassFromString(name) as? NSObject.Type)?.init() }
    private static func ask(_ object: NSObject, _ name: String) -> Bool? {
        let selector = NSSelectorFromString(name)
        return object.responds(to: selector) ? unsafeBitCast(object.method(for: selector), to: (@convention(c) (AnyObject, Selector) -> Bool).self)(object, selector) : nil
    }
    private static func tell(_ object: NSObject, _ name: String, _ on: Bool) -> Bool {
        let selector = NSSelectorFromString(name)
        return object.responds(to: selector) && unsafeBitCast(object.method(for: selector), to: (@convention(c) (AnyObject, Selector, Bool) -> Bool).self)(object, selector, on)
    }
    static var nightShiftOn: Bool? {
        guard let client = client("CBBlueLightClient") else { return nil }
        let selector = NSSelectorFromString("getBlueLightStatus:")
        guard client.responds(to: selector) else { return nil }
        // Une fiche d'une quarantaine d'octets ; le deuxième dit si Night Shift est allumé.
        var status = [UInt8](repeating: 0, count: 128)
        let ok = status.withUnsafeMutableBytes { unsafeBitCast(client.method(for: selector), to: (@convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool).self)(client, selector, $0.baseAddress!) }
        return ok ? status[1] != 0 : nil
    }
    static func nightShift() -> Bool? { guard let now = nightShiftOn, let client = client("CBBlueLightClient"), tell(client, "setEnabled:", !now) else { return nil }; return !now }
    static var trueToneOn: Bool? { client("CBTrueToneClient").flatMap { ask($0, "supported") == true ? ask($0, "enabled") : nil } }
    static func trueTone() -> Bool? { guard let now = trueToneOn, let client = client("CBTrueToneClient"), tell(client, "setEnabled:", !now) else { return nil }; return !now }

    /// L'écran reste allumé jusqu'à ce qu'on le redemande, ou qu'on quitte l'app.
    private static var awakeID: IOPMAssertionID = 0
    static var awake: Bool { awakeID != 0 }
    @discardableResult static func stayAwake() -> Bool {
        if awake { IOPMAssertionRelease(awakeID); awakeID = 0 }
        else { var id: IOPMAssertionID = 0; if IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Aero Notch garde l’écran allumé" as CFString, &id) == kIOReturnSuccess { awakeID = id } }
        return awake
    }

    static func wifi() -> Bool? {
        guard let card = CWWiFiClient.shared().interface() else { return nil }
        let on = card.powerOn()
        return (try? card.setPower(!on)) != nil ? !on : nil
    }
    private static let bluetoothLibrary = dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_NOW)
    static var bluetoothOn: Bool? { dlsym(bluetoothLibrary, "IOBluetoothPreferenceGetControllerPowerState").map { unsafeBitCast($0, to: (@convention(c) () -> Int32).self)() != 0 } }
    /// Sans l'autorisation Bluetooth, macOS ne répond pas. La première lecture la lui fait demander.
    static var bluetoothAllowed: Bool {
        if CBCentralManager.authorization == .notDetermined { _ = bluetoothOn }
        return CBCentralManager.authorization == .allowedAlways
    }
    static func bluetooth() -> Bool? {
        guard let now = bluetoothOn, let set = dlsym(bluetoothLibrary, "IOBluetoothPreferenceSetControllerPowerState") else { return nil }
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(now ? 0 : 1)
        return !now
    }
}

// MARK: - Le presse-papiers

@MainActor
enum Clip {
    static func write(_ text: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
    /// Ne garde que le texte, sans couleurs ni polices. Faux s'il n'y a pas de texte.
    static func plain() -> Bool { guard let text = NSPasteboard.general.string(forType: .string) else { return false }; write(text); return true }

    private static var sampler: NSColorSampler?
    /// La loupe de macOS : on clique un point de l'écran, sa couleur est copiée.
    static func color(_ done: @escaping @MainActor (String, RGB) -> Void) {
        let new = NSColorSampler(); sampler = new
        new.show { color in
            sampler = nil
            guard let c = color?.usingColorSpace(.sRGB) else { return }
            let text = String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
            write(text); done(text, RGB(c.redComponent, c.greenComponent, c.blueComponent))
        }
    }

    private static var turn = 0
    /// macOS copie une zone de l'écran, puis on y lit le texte. Rien n'est enregistré, tout se fait sur le Mac.
    static func text(_ done: @escaping @MainActor (Bool) -> Void) -> Bool {
        let before = NSPasteboard.general.changeCount
        guard Run.hotkey(31, code: 21, flags: [.maskCommand, .maskControl, .maskShift]) else { return false }
        turn += 1
        let mine = turn
        Task {
            // Le temps de choisir la zone. Abandonné par Échap : on n'y revient pas.
            for _ in 0..<200 {
                try? await Task.sleep(for: .milliseconds(200))
                guard mine == turn else { return }
                guard NSPasteboard.general.changeCount != before else { continue }
                guard let image = NSImage(pasteboard: .general)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
                let text = await Task.detached { read(image) }.value
                if !text.isEmpty { write(text) }
                return done(!text.isEmpty)
            }
        }
        return true
    }
    nonisolated static func read(_ image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["fr-FR", "en-US"]; request.recognitionLevel = .accurate; request.usesLanguageCorrection = true
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
