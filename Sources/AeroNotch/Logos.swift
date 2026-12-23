import AppKit
import NotchCore

/// Les logos des sites, demandés une seule fois au site lui-même, puis gardés sur le Mac.
/// La demande ne dit rien de la notification : ni compte, ni cookie, ni nom de l'app.
@MainActor
enum Logos {
    struct Found { let image: NSImage; let name: String? }
    private static var memory: [String: Found] = [:], asked: [String: Date] = [:]
    private static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Aero Notch/logos", isDirectory: true)

    static func saved(_ site: Site) -> Found? {
        if let found = memory[site.host] { return found }
        guard let image = NSImage(contentsOf: folder.appendingPathComponent(site.host + ".png")) else { return nil }
        let found = Found(image: image, name: try? String(contentsOf: folder.appendingPathComponent(site.host + ".txt"), encoding: .utf8))
        memory[site.host] = found
        return found
    }
    static func ask(_ site: Site) async -> Found? {
        // Un site muet n'est pas redemandé à chaque notification.
        if let last = asked[site.host], Date().timeIntervalSince(last) < 3600 { return nil }
        asked[site.host] = Date()
        guard let (data, name) = await fetch(site.host), let raw = NSImage(data: data), let image = tile(raw) else { return nil }
        let found = Found(image: image, name: name)
        memory[site.host] = found
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { try? png.write(to: folder.appendingPathComponent(site.host + ".png")) }
        if let name { try? name.write(to: folder.appendingPathComponent(site.host + ".txt"), atomically: true, encoding: .utf8) }
        return found
    }

    nonisolated private static func fetch(_ host: String) async -> (Data, String?)? {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 5; settings.timeoutIntervalForResource = 10
        settings.httpShouldSetCookies = false; settings.httpCookieAcceptPolicy = .never
        settings.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"]
        let session = URLSession(configuration: settings)
        defer { session.finishTasksAndInvalidate() }
        func get(_ url: URL, _ limit: Int) async -> (Data, URL)? {
            guard let (data, answer) = try? await session.data(from: url), (answer as? HTTPURLResponse)?.statusCode == 200, data.count <= limit else { return nil }
            return (data, answer.url ?? url)
        }
        // Le site, puis sa page principale : « web.exemple.com » n'a parfois rien à montrer.
        let main = "www." + host.split(separator: ".").suffix(2).joined(separator: ".")
        for name in host == main ? [host] : [host, main] {
            guard let home = URL(string: "https://\(name)/") else { continue }
            let page = await get(home, 4_000_000), html = page.map { String(decoding: $0.0, as: UTF8.self) } ?? "", base = page?.1 ?? home
            let tries = Site.logos(in: html, base: base).prefix(3) + ["/apple-touch-icon.png", "/favicon.ico"].compactMap { URL(string: $0, relativeTo: base)?.absoluteURL }
            for url in tries {
                if let (data, _) = await get(url, 3_000_000), (NSBitmapImageRep.imageReps(with: data).map(\.pixelsWide).max() ?? 0) >= 32 { return (data, Site.title(in: html)) }
            }
        }
        return nil
    }
    /// Aux mêmes proportions qu'une icône de Mac : un carré arrondi, avec un peu d'air autour.
    static func tile(_ raw: NSImage) -> NSImage? {
        guard let bitmap = raw.representations.compactMap({ $0 as? NSBitmapImageRep }).max(by: { $0.pixelsWide < $1.pixelsWide }) else { return nil }
        func solid(_ x: Double, _ y: Double) -> Bool {
            (bitmap.colorAt(x: Int(x * Double(bitmap.pixelsWide - 1)), y: Int(y * Double(bitmap.pixelsHigh - 1)))?.alphaComponent ?? 1) > 0.9
        }
        // Une icône qui a déjà sa forme de carré arrondi remplit la case ; un dessin détouré, non.
        let full = [(0.5, 0.03), (0.5, 0.97), (0.03, 0.5), (0.97, 0.5), (0.12, 0.12), (0.88, 0.12), (0.12, 0.88), (0.88, 0.88)].allSatisfy { solid($0.0, $0.1) }
        let clear = !full && ![(0.0, 0.0), (1.0, 0.0), (0.0, 1.0)].allSatisfy { solid($0.0, $0.1) }
        let side = 160, box = NSRect(x: 14, y: 14, width: 132, height: 132)
        guard let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: canvas) else { return nil }
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context; context.imageInterpolation = .high
        NSBezierPath(roundedRect: box, xRadius: 30, yRadius: 30).addClip()
        // Un logo détouré se pose sur du blanc, sinon il se perd dans le verre.
        if clear { NSColor.white.setFill(); box.fill() }
        let scale = (clear ? 100.0 : 132.0) / Double(max(bitmap.pixelsWide, bitmap.pixelsHigh)), w = Double(bitmap.pixelsWide) * scale, h = Double(bitmap.pixelsHigh) * scale
        bitmap.draw(in: NSRect(x: 80 - w / 2, y: 80 - h / 2, width: w, height: h), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        let image = NSImage(size: NSSize(width: 80, height: 80)); image.addRepresentation(canvas)
        return image
    }
}
