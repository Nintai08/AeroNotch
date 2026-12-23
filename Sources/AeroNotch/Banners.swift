import AppKit
import ApplicationServices
import NotchCore

/// Une notification reçue par macOS.
struct Message: Equatable, Identifiable {
    let id, app, title, subtitle, body: String
    /// Elle vient de l'iPhone.
    var phone = false
    /// Le site qui l'envoie, si elle passe par un navigateur : c'est lui qu'on montre. L'app reste le navigateur, pour le clic.
    var site: Site?
    var from: String { site?.name ?? app }
    var text: String {
        let lines = [subtitle, body].map { site == nil ? $0 : Site.clean($0) }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

/// Lit les bannières de macOS par l'Accessibilité, au moment où elles arrivent, et les écarte de l'écran :
/// l'encoche les montre à leur place. Rien n'est enregistré, rien ne sort du Mac.
/// Les alertes avec des boutons (appels, rappels) restent aussi à leur place : on en a besoin pour répondre.
final class Banners: @unchecked Sendable {
    private let queue = DispatchQueue(label: "fr.alexismarx.aeronotch.notifications", qos: .userInteractive)
    private let lock = NSLock()
    private var accepting_ = true
    /// Faux quand l'encoche est occupée : la bannière reste alors à macOS.
    var accepting: Bool { get { lock.withLock { accepting_ } } set { lock.withLock { accepting_ = newValue } } }
    private var quiet_ = false
    /// Concentration : aucune bannière ne passe, même si l'encoche est occupée. Les alertes à boutons, si.
    var quiet: Bool { get { lock.withLock { quiet_ } } set { lock.withLock { quiet_ = newValue } } }
    var onMessage: @MainActor (Message) -> Void = { _ in }

    private var observer: AXObserver?
    private var pid: pid_t = 0
    private var app: AXUIElement?
    private var known: [String] = []
    private var elements: [String: AXUIElement] = [:]
    private var looking = false
    private var timer: Timer?

    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "notifications") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "notifications") }
    }
    /// Laisser aussi la bannière de macOS dans son coin.
    static var keepOriginal: Bool {
        get { UserDefaults.standard.bool(forKey: "banniereAussi") }
        set { UserDefaults.standard.set(newValue, forKey: "banniereAussi") }
    }

    @MainActor func start(ask: Bool) {
        if Self.on, ask, !AXIsProcessTrusted() {
            AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        attach()
        // L'autorisation peut arriver plus tard, et le Centre de notifications redémarre parfois.
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.attach() } }
        timer?.tolerance = 1
    }
    @MainActor private func attach() {
        guard AXIsProcessTrusted(), let running = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first else { return }
        guard running.processIdentifier != pid else { return }
        let new = running.processIdentifier
        var made: AXObserver?
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverCreate(new, { _, _, _, context in
            guard let context else { return }
            let me = Unmanaged<Banners>.fromOpaque(context).takeUnretainedValue()
            me.queue.async { me.look() }
        }, &made) == .success, let made else { return }
        let element = AXUIElementCreateApplication(new)
        AXUIElementSetMessagingTimeout(element, 0.5)
        guard AXObserverAddNotification(made, element, kAXWindowCreatedNotification as CFString, me) == .success else { return }
        AXObserverAddNotification(made, element, "AXLayoutChanged" as CFString, me)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(made), .commonModes)
        observer = made; pid = new
        queue.async { self.app = element }
    }

    private static func get(_ e: AXUIElement, _ key: String) -> Any? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, key as CFString, &v) == .success ? v : nil }
    private static func children(_ e: AXUIElement) -> [AXUIElement] { get(e, "AXChildren") as? [AXUIElement] ?? [] }
    private static func place(_ e: AXUIElement, _ point: CGPoint) { var p = point; if let v = AXValueCreate(.cgPoint, &p) { AXUIElementSetAttributeValue(e, "AXPosition" as CFString, v) } }

    private func look() {
        let quiet = quiet
        guard Self.on || quiet, let app else { return }
        let windows = Self.get(app, "AXWindows") as? [AXUIElement] ?? []
        for window in windows {
            var found: [(element: AXUIElement, alert: Bool)] = [], center = false
            func walk(_ e: AXUIElement, _ depth: Int) {
                guard depth < 7, !center else { return }
                let id = Self.get(e, "AXIdentifier") as? String ?? ""
                // Le Centre de notifications lui-même est ouvert : on n'y touche pas.
                if id == "AXNotificationListItems" || id == "widget-editor-button" { center = true; return }
                let kind = Self.get(e, "AXSubrole") as? String ?? ""
                if kind.hasPrefix("AXNotificationCenter") { found.append((e, kind.contains("Alert"))); return }
                Self.children(e).forEach { walk($0, depth + 1) }
            }
            walk(window, 0)
            if center { Self.place(window, .zero); continue }
            guard !found.isEmpty else { continue }
            let taking = accepting || quiet
            var fresh: [Message] = [], waiting = false
            for (element, _) in found {
                guard let message = Self.read(element) else { waiting = true; continue }
                guard !known.contains(message.id) else { continue }
                known.append(message.id); if known.count > 60 { known.removeFirst(20) }
                elements[message.id] = element
                fresh.append(message)
            }
            guard taking, !fresh.isEmpty else { if waiting { continue }; continue }
            if quiet || !Self.keepOriginal, !found.contains(where: \.alert) { Self.place(window, CGPoint(x: 0, y: 5000)) }
            DispatchQueue.main.async { MainActor.assumeIsolated { fresh.forEach(self.onMessage) } }
        }
        if windows.isEmpty { elements = [:] }
        else if !looking {
            // Tant qu'une bannière est là, d'autres peuvent s'y ajouter sans prévenir.
            looking = true
            queue.asyncAfter(deadline: .now() + 0.2) { self.looking = false; self.look() }
        }
    }

    private static func read(_ banner: AXUIElement) -> Message? {
        var texts: [String: String] = [:], id = get(banner, "AXIdentifier") as? String ?? ""
        func walk(_ e: AXUIElement, _ depth: Int) {
            if get(e, "AXRole") as? String == "AXStaticText", let name = get(e, "AXIdentifier") as? String, ["title", "subtitle", "body"].contains(name), texts[name] == nil { texts[name] = get(e, "AXValue") as? String }
            if depth < 5 { children(e).forEach { walk($0, depth + 1) } }
        }
        walk(banner, 0)
        let title = texts["title"] ?? "", body = texts["body"] ?? ""
        guard !(title + body).isEmpty else { return nil }
        if id.isEmpty { id = title + "|" + body }
        let from = origin(of: get(banner, "AXDescription") as? String ?? "", title: title, subtitle: texts["subtitle"] ?? "", body: body)
        return Message(id: id, app: from.app, title: title, subtitle: texts["subtitle"] ?? "", body: body, phone: from.phone, site: Site.find(app: from.app, subtitle: texts["subtitle"] ?? "", body: body))
    }

    /// Comme un clic sur la bannière ; si elle est déjà partie, on ouvre l'app.
    func open(_ message: Message) {
        queue.async {
            if let element = self.elements[message.id], AXUIElementPerformAction(element, kAXPressAction as CFString) == .success { return }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let url = Apps.url(named: message.app) else { return }
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            } }
        }
    }
}

/// Retrouver une app par son nom, tel que macOS l'écrit.
@MainActor
enum Apps {
    private static var found: [String: URL] = [:], searched = Date.distantPast
    static func url(named name: String) -> URL? {
        guard !name.isEmpty else { return nil }
        if let url = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == name })?.bundleURL { return url }
        // Une app installée entre-temps se trouve aussi, sans relire les dossiers à chaque fois.
        if found[name] == nil, Date().timeIntervalSince(searched) > 60 {
            searched = Date(); found = [:]
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            for folder in ["/System/Applications", "/System/Applications/Utilities", "/Applications", "/Applications/Utilities", home + "/Applications", home + "/Applications/Chrome Apps.localized", home + "/Applications/Edge Apps.localized", home + "/Applications/Brave Browser Apps.localized"] {
                for file in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where file.hasSuffix(".app") {
                    let path = folder + "/" + file
                    found[FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")] = URL(fileURLWithPath: path)
                }
            }
        }
        return found[name]
    }
    static func icon(_ url: URL?) -> NSImage? { url.map { NSWorkspace.shared.icon(forFile: $0.path) } }
    static func icon(bundle: String) -> NSImage? { icon(NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)) }
}
