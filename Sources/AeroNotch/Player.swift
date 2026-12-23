import AppKit
import NotchCore

/// Le lecteur de macOS, à travers l'assistant (voir Assistant/lecture.m) : le morceau en cours et ses commandes.
@MainActor
final class Player {
    struct Cover { let image: NSImage; let color: RGB?; var ratio: CGFloat = 1 }
    enum Command: Int { case toggle = 2, next = 4, previous = 5 }

    /// Ce qu'on montre : le lecteur annoncé à macOS, sinon un lecteur qui n'annonce rien.
    var onChange: (Track?, Cover?) -> Void = { _, _ in }
    private var announced: (Track?, Cover?) = (nil, nil)
    private var silent: Track?
    private var timer: Timer?
    private let sound: Sound
    init(sound: Sound) { self.sound = sound }
    private var process: Process?
    private var input: FileHandle?
    private var buffer = Data()
    private var track: Track?
    private var cover: Cover?
    private var coverKey = ""
    private var waiting: DispatchWorkItem?
    private var failures = 0
    private let queue = DispatchQueue(label: "fr.alexismarx.aeronotch.pochette", qos: .userInitiated)

    func start() {
        launch()
        timer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.listen() } }
        timer?.tolerance = 0.5
    }
    private func launch() {
        guard let library = Bundle.main.path(forResource: "liblecture", ofType: "dylib") else { return NSLog("Assistant de lecture absent") }
        let process = Process(), output = Pipe(), entry = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = ["-MDynaLoader", "-e", """
        my $l = DynaLoader::dl_load_file($ARGV[0], 0) or die DynaLoader::dl_error(); \
        my $s = DynaLoader::dl_find_symbol($l, "aero_stream") or die "symbole absent"; \
        DynaLoader::dl_install_xsub("main::go", $s); go();
        """, library]
        process.standardOutput = output
        process.standardInput = entry
        process.standardError = FileHandle.nullDevice
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.received(data) } }
        }
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.restart() } }
        }
        do { try process.run() } catch { return NSLog("Assistant de lecture : %@", error.localizedDescription) }
        self.process = process
        input = entry.fileHandleForWriting
    }
    func stop() { timer?.invalidate(); process?.terminationHandler = nil; try? input?.close(); process?.terminate() }

    /// S'il tombe, on le relance, de moins en moins vite.
    private func restart() {
        input = nil; buffer = Data(); failures += 1
        deliver(nil, art: nil)
        guard failures < 8 else { return NSLog("Assistant de lecture arrêté après %d essais", failures) }
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(failures * 2)) { [weak self] in self?.launch() }
    }

    func send(_ command: Command) { write("cmd \(command.rawValue)") }
    func seek(_ seconds: Double) { write(String(format: "seek %.2f", locale: Locale(identifier: "en_US_POSIX"), seconds)) }
    private func write(_ line: String) { try? input?.write(contentsOf: Data((line + "\n").utf8)) }

    private func received(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 10) {
            let line = Data(buffer[buffer.startIndex..<end])
            buffer = Data(buffer[buffer.index(after: end)...])
            if let parsed = Track.parse(line) { failures = 0; deliver(parsed.track, art: parsed.art) }
        }
    }

    private func deliver(_ new: Track?, art: Data?) {
        waiting?.cancel(); waiting = nil
        let changed = new?.key != track?.key
        track = new
        guard let new else { cover = nil; coverKey = ""; return publish(nil, nil) }
        if let art {
            let key = new.artKey
            queue.async { [weak self] in
                let made = Self.cover(art)
                DispatchQueue.main.async { MainActor.assumeIsolated {
                    guard let self, self.track?.key == new.key else { return }
                    self.waiting?.cancel(); self.waiting = nil
                    self.cover = made; self.coverKey = key
                    self.publish(self.track, made)
                } }
            }
            // Le titre n'attend pas une pochette qui tarde.
            if changed { hold(0.5) }
        } else if changed, new.artKey.isEmpty || new.artKey != coverKey {
            hold(0.7)
        } else {
            publish(new, cover)
        }
    }
    /// La pochette arrive juste après le titre : on attend un peu pour tout montrer d'un coup.
    private func hold(_ delay: Double) {
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.cover = nil; self.coverKey = ""
            self.publish(self.track, nil)
        }
        waiting = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: Compléter, ou remplacer

    private func publish(_ track: Track?, _ cover: Cover?) {
        announced = (track, cover)
        if track?.playing == true { silent = nil }
        emit()
    }
    private func emit() {
        if let silent, announced.0?.playing != true { return onChange(silent, Self.icon(silent.app)) }
        guard var track = announced.0 else { return onChange(nil, nil) }
        if track.title.isEmpty { track.title = Self.window(track.app) ?? "Lecture en cours" }
        onChange(track, announced.1 ?? Self.icon(track.app))
    }

    /// VLC, un vieux lecteur… : certains jouent sans rien dire à macOS. On regarde alors quelle app de vidéo ou de musique fait du son.
    private func listen() {
        guard announced.0?.playing != true else { return }
        sound.playing { [weak self] pids in
            guard let self, self.announced.0?.playing != true else { return }
            let app = pids.lazy.compactMap { NSRunningApplication(processIdentifier: $0) }.first { $0.activationPolicy == .regular && Self.isPlayer($0) }
            let found = app.flatMap { app -> Track? in
                guard let id = app.bundleIdentifier else { return nil }
                var track = Track(title: Self.window(id) ?? app.localizedName ?? "Lecture en cours", artist: app.localizedName ?? "", app: id)
                if track.title == track.artist { track.artist = "Lecture en cours" }
                track.controllable = false
                return track
            }
            guard found != self.silent else { return }
            self.silent = found
            self.emit()
        }
    }
    private static let players = ["org.videolan.vlc", "com.colliderli.iina", "io.mpv", "com.apple.quicktimeplayerx", "com.apple.tv", "com.stremio.stremio", "com.firecore.infuse", "tv.plex.desktop", "tv.plex.player.desktop"]
    private static func isPlayer(_ app: NSRunningApplication) -> Bool {
        guard let id = app.bundleIdentifier?.lowercased() else { return false }
        if players.contains(id) { return true }
        let kind = app.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary?["LSApplicationCategoryType"] as? String }
        return kind == "public.app-category.video" || kind == "public.app-category.music"
    }
    /// Le nom de la fenêtre : celui du film, le plus souvent.
    private static func window(_ bundle: String) -> String? {
        guard AXIsProcessTrusted(), let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.25)
        var main: CFTypeRef?, title: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXMainWindowAttribute as CFString, &main) == .success, let main, CFGetTypeID(main) == AXUIElementGetTypeID(),
              AXUIElementCopyAttributeValue(main as! AXUIElement, kAXTitleAttribute as CFString, &title) == .success, let text = title as? String, !text.isEmpty else { return nil }
        return text
    }
    private static var icons: [String: Cover] = [:]
    private static func icon(_ bundle: String) -> Cover? {
        if let made = icons[bundle] { return made }
        guard let image = Apps.icon(bundle: bundle) else { return nil }
        let made = Cover(image: image, color: color(of: image))
        icons[bundle] = made
        return made
    }
    static func color(of image: NSImage) -> RGB? { image.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap(color(of:)) }

    nonisolated private static func cover(_ data: Data) -> Cover? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 240,
                                                                          kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
        return Cover(image: NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height)), color: color(of: image), ratio: CGFloat(image.width) / CGFloat(max(1, image.height)))
    }
    nonisolated private static func color(of image: CGImage) -> RGB? {
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? Palette.dominant(pixels) : nil
    }
}
