import AppKit
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

/// Les fichiers posés sur l'encoche. Ce sont les originaux : rien n'est copié ni déplacé.
@MainActor
final class Shelf: ObservableObject {
    struct Item: Identifiable, Equatable {
        let id = UUID()
        let url: URL
        var picture: NSImage
        static func == (a: Item, b: Item) -> Bool { a.id == b.id && a.picture === b.picture }
    }
    @Published private(set) var items: [Item] = [] { didSet { if Self.saving { UserDefaults.standard.set(items.map(\.url.path), forKey: "depot") } } }
    static var saving = true
    @Published var selected: Set<UUID> = []
    /// On choisit un format.
    @Published var choosing = false
    @Published private(set) var progress: Double?
    @Published private(set) var status = ""
    @Published private(set) var failed = false
    private var work: Task<Void, Never>?
    private var service: NSSharingService?

    init() {
        add((UserDefaults.standard.stringArray(forKey: "depot") ?? []).map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }, select: false)
    }

    /// Ce sur quoi portent les boutons : la sélection, sinon tout.
    var targets: [Item] { let chosen = items.filter { selected.contains($0.id) }; return chosen.isEmpty ? items : chosen }
    var formats: [FileFormat] { FileTools.targets(for: targets.map(\.url)) }

    func add(_ urls: [URL], select: Bool = false) {
        let new = urls.filter { url in !items.contains { $0.url.standardizedFileURL == url.standardizedFileURL } }.map { Item(url: $0, picture: NSWorkspace.shared.icon(forFile: $0.path)) }
        withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
            items.insert(contentsOf: new, at: 0)
            if select { selected = Set(items.filter { urls.contains($0.url) }.map(\.id)) }
        }
        choosing = false
        say("")
        for item in new { thumbnail(item) }
    }
    private func thumbnail(_ item: Item) {
        let request = QLThumbnailGenerator.Request(fileAt: item.url, size: CGSize(width: 56, height: 56), scale: 2, representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] made, _ in
            guard let image = made?.nsImage else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self, let i = self.items.firstIndex(where: { $0.id == item.id }) else { return }
                self.items[i].picture = image
            } }
        }
    }
    func toggle(_ item: Item) { if selected.remove(item.id) == nil { selected.insert(item.id) }; choosing = false }
    /// Retire du dépôt ; le fichier, lui, reste où il est.
    func remove(_ gone: [Item]) {
        withAnimation(.spring(duration: 0.3)) { items.removeAll { item in gone.contains { $0.id == item.id } } }
        selected.subtract(gone.map(\.id))
        choosing = false
        say("")
    }
    /// Un fichier effacé ou déplacé entre-temps.
    func clean() { let gone = items.filter { !FileManager.default.fileExists(atPath: $0.url.path) }; if !gone.isEmpty { remove(gone) } }

    private func say(_ text: String, failed bad: Bool = false) { status = text; failed = bad }

    func convert(_ format: FileFormat) {
        let sources = targets
        guard work == nil, !sources.isEmpty else { return }
        choosing = false; progress = 0
        say(format.kind == .convert ? "Conversion en \(format.label)…" : format.label + "…")
        work = Task {
            var made: [URL] = [], problem: String?
            for (i, item) in sources.enumerated() {
                do {
                    let url = try await FileTools.convert(item.url, to: format) { part in
                        DispatchQueue.main.async { MainActor.assumeIsolated { if self.work != nil { self.progress = (Double(i) + min(1, max(0, part))) / Double(sources.count) } } }
                    }
                    made.append(url)
                } catch { problem = Task.isCancelled ? "Arrêté" : error.localizedDescription }
                if Task.isCancelled { break }
            }
            work = nil; progress = nil
            if !made.isEmpty { add(made, select: true) }
            if let problem { say(problem, failed: true) }
            else if format.kind == .ocr { say("Texte copié, et gardé dans un fichier") }
            else { say(made.count == 1 ? "« \(made[0].lastPathComponent) » est prêt, à côté de l’original" : "\(made.count) fichiers prêts, à côté des originaux") }
        }
    }
    func cancel() { work?.cancel() }

    func airdrop(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: urls) else { return say("AirDrop indisponible : allume le Wi-Fi et le Bluetooth", failed: true) }
        self.service = service
        NSApp.activate(ignoringOtherApps: true)   // sinon sa fenêtre s'ouvre derrière les autres
        service.perform(withItems: urls)
    }
    func reveal() { NSWorkspace.shared.activateFileViewerSelecting(targets.map(\.url)) }
}

/// La vignette qu'on attrape : un clic la choisit, la tirer emporte le fichier (et toute la sélection avec).
struct Handle: NSViewRepresentable {
    let item: Shelf.Item
    let shelf: Shelf
    func makeNSView(context: Context) -> Grip { let v = Grip(); v.item = item; v.shelf = shelf; return v }
    func updateNSView(_ view: Grip, context: Context) { view.item = item }

    final class Grip: NSView, NSDraggingSource {
        var item: Shelf.Item!
        weak var shelf: Shelf?
        private var start: NSPoint?
        /// Un fichier qu'on sort du dépôt ne doit pas être pris pour un fichier qui arrive.
        @MainActor static var carrying = false

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { start = event.locationInWindow }
        override func mouseUp(with event: NSEvent) { if start != nil { shelf?.toggle(item) }; start = nil }
        override func mouseDragged(with event: NSEvent) {
            guard let from = start, hypot(event.locationInWindow.x - from.x, event.locationInWindow.y - from.y) > 4, let shelf else { return }
            start = nil
            let all = shelf.selected.contains(item.id) ? shelf.targets : [item!]
            let pieces = all.enumerated().map { i, one -> NSDraggingItem in
                let piece = NSDraggingItem(pasteboardWriter: one.url as NSURL)
                piece.setDraggingFrame(NSRect(x: bounds.midX - 26 + CGFloat(i * 5), y: bounds.midY - 26 - CGFloat(i * 5), width: 52, height: 52), contents: one.picture)
                return piece
            }
            Self.carrying = true
            beginDraggingSession(with: pieces, event: event, source: self)
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { context == .outsideApplication ? [.copy, .link, .generic] : [] }
        func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) { DispatchQueue.main.async { Self.carrying = false } }
    }
}

/// Reçoit ce qu'on lâche sur l'encoche : des fichiers, ou une image tirée d'une page web.
final class Landing: NSView {
    enum Side { case keep, airdrop }
    var onHover: (Side?) -> Void = { _ in }
    var onDrop: ([URL], Side) -> Void = { _, _ in }
    /// Largeur de la case AirDrop, à droite.
    var side: (NSPoint) -> Side = { _ in .keep }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL] + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) })
    }
    required init?(coder: NSCoder) { fatalError() }

    static func holdsFiles(_ board: NSPasteboard) -> Bool {
        let types = board.types ?? []
        return types.contains(.fileURL) || types.contains { NSFilePromiseReceiver.readableDraggedTypes.contains($0.rawValue) }
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !Handle.Grip.carrying else { return [] }
        onHover(side(convert(sender.draggingLocation, from: nil)))
        return sender.draggingSourceOperationMask.contains(.copy) ? .copy : sender.draggingSourceOperationMask.contains(.generic) ? .generic : .link
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { onHover(nil) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let place = side(convert(sender.draggingLocation, from: nil)), board = sender.draggingPasteboard
        let urls = (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        if !urls.isEmpty { onDrop(urls, place); return true }
        let promises = board.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
        for promise in promises {
            promise.receivePromisedFiles(atDestination: Storage.folder, options: [:], operationQueue: .main) { [weak self] url, error in
                guard error == nil else { return }
                MainActor.assumeIsolated { self?.onDrop([url], place) }
            }
        }
        return !promises.isEmpty
    }
}
