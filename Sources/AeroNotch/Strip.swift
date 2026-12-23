import AppKit

/// En plein écran, macOS peint une bande noire de chaque côté de l'encoche.
/// Une fenêtre par plein écran pose dessus le haut du fond d'écran : elle glisse avec lui.
/// Elle s'efface quand la souris monte, pour laisser voir les menus, et reste noire pour les jeux et les vidéos.
@MainActor
final class Strip {
    private final class Band: NSPanel {
        override func constrainFrameRect(_ rect: NSRect, to screen: NSScreen?) -> NSRect { rect }
    }
    private var bands: [UInt64: Band] = [:]
    private var image: (key: String, image: CGImage)?
    private var menusSince: Date?
    private var timer: Timer?
    /// La souris est sur l'encoche : les menus restent cachés derrière la bande.
    var overIsland: () -> Bool = { false }
    var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "bande") as? Bool ?? false }
        set { UserDefaults.standard.set(newValue, forKey: "bande"); update() }
    }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification, NSWorkspace.didWakeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.update() } }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reset() }
        }
        // Le changement de fond ou de mode clair/sombre, et le début d'une vidéo, ne s'annoncent pas.
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.update() } }
        timer?.tolerance = 0.5
        update()
    }
    private func reset() { bands.values.forEach { $0.orderOut(nil) }; bands = [:]; image = nil; update() }

    /// Le dernier bureau visité : c'est son fond qu'on prolonge.
    private var desktop: String?

    func update() {
        let space = Spaces.current, desktops = Spaces.desktops
        if let here = desktops.first(where: { $0.id == space }) { desktop = here.uuid }
        if !desktops.contains(where: { $0.uuid == desktop }) { desktop = desktops.first?.uuid }
        guard enabled, let screen = Screen.notched, Spaces.isFullScreen(space), !Screen.covered(screen), !Screen.playsVideo() else {
            return bands[space].map { fade($0, to: 0) } ?? ()
        }
        let height = screen.safeAreaInsets.top + 1
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        guard let url = Screen.wallpaper(desktop: desktop, screen: screen) else { return }
        let key = "\(url.path)|\(dark)|\(screen.frame)"
        if image?.key != key {
            guard let made = Screen.strip(of: url, screen, height: height, dark: dark) else { return }
            image = (key, made)
        }
        let band = bands[space] ?? make(screen, height: height, space: space)
        band.contentView?.layer?.contents = image?.image
        if menusSince == nil { fade(band, to: 1) }
    }

    private func make(_ screen: NSScreen, height: CGFloat, space: UInt64) -> Band {
        let frame = NSRect(x: screen.frame.minX, y: screen.frame.maxY - height, width: screen.frame.width, height: height)
        let band = Band(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        band.level = NSWindow.Level(rawValue: 28)   // au-dessus de la barre des menus (24 à 26)
        band.isOpaque = false; band.backgroundColor = .clear; band.hasShadow = false; band.alphaValue = 0
        band.ignoresMouseEvents = true; band.hidesOnDeactivate = false; band.isReleasedWhenClosed = false
        band.collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        let view = NSView(); view.wantsLayer = true; view.layer?.contentsGravity = .resize
        band.contentView = view
        band.setFrame(frame, display: true)
        band.orderFrontRegardless()
        Spaces.attach(band, to: space)
        bands[space] = band
        return band
    }
    private func fade(_ band: Band, to alpha: CGFloat) {
        guard abs(band.alphaValue - alpha) > 0.01 else { return }
        NSAnimationContext.runAnimationGroup { $0.duration = alpha == 0 ? 0.12 : 0.28; band.animator().alphaValue = alpha }
    }

    /// Appelé à chaque mouvement de la souris.
    func mouse(_ point: NSPoint) {
        guard let band = bands[Spaces.current] else { return }
        let inBar = point.y >= band.frame.minY && band.frame.minX...band.frame.maxX ~= point.x
        if inBar && !overIsland() { menusSince = Date(); fade(band, to: 0) }
        else if menusSince != nil, !Self.menuOpen { menusSince = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in if self?.menusSince == nil { self?.update() } } }
    }
    private static var menuOpen: Bool {
        (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []).contains { ($0[kCGWindowLayer as String] as? Int) == 101 }
    }
}
