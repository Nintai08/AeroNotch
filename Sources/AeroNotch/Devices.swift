import AppKit
import DiskArbitration
import IOKit
import NotchCore

/// Ce qui vient d'être branché ou connecté : USB, disques, écrans, souris, claviers et manettes sans fil.
/// Lu dans le registre de macOS : aucune autorisation à demander.
@MainActor
final class Devices {
    var onArrival: (Notice) -> Void = { _ in }
    /// Une précision arrivée après coup : batterie, nom du disque.
    var onDetail: (UUID, (inout Notice) -> Void) -> Void = { _, _ in }

    private var filter = Arrivals()
    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []
    private var plugged: [String] = []
    private var burst: DispatchWorkItem?
    private var lastUSB: (id: UUID, time: Double)?
    private var screens: Set<UInt32> = []
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    func start() {
        screens = Set(NSScreen.screens.map(Self.number))
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        let me = Unmanaged.passUnretained(self).toOpaque()
        watch("IOUSBHostDevice", me) { context, iterator in Devices.each(iterator) { entry in
            guard let name = Devices.usbName(entry), let context else { return }
            MainActor.assumeIsolated { Unmanaged<Devices>.fromOpaque(context).takeUnretainedValue().usb(name) }
        } }
        watch("IOHIDDevice", me) { context, iterator in Devices.each(iterator) { entry in
            guard let name = Devices.wirelessName(entry), let context else { return }
            MainActor.assumeIsolated { Unmanaged<Devices>.fromOpaque(context).takeUnretainedValue().wireless(name, .wireless) }
        } }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if let self { self.filter.woke(now: self.now) } } }
        center.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main) { [weak self] note in
            let url = note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL
            MainActor.assumeIsolated { if let url { self?.mounted(url) } }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.screensChanged() } }
    }

    private func watch(_ name: String, _ me: UnsafeMutableRawPointer, _ found: @escaping IOServiceMatchingCallback) {
        var iterator: io_iterator_t = 0
        guard let port, IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching(name), found, me, &iterator) == KERN_SUCCESS else { return }
        // Il faut vider la première liste (ce qui est déjà là) pour recevoir la suite.
        Self.each(iterator) { _ in }
        iterators.append(iterator)
    }
    nonisolated private static func each(_ iterator: io_iterator_t, _ body: (io_object_t) -> Void) {
        while case let entry = IOIteratorNext(iterator), entry != 0 { body(entry); IOObjectRelease(entry) }
    }
    nonisolated private static func value(_ entry: io_object_t, _ key: String) -> Any? { IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }

    // MARK: USB

    nonisolated static func usbName(_ entry: io_object_t) -> String? {
        // Les multiprises (9) et les fiches techniques des adaptateurs (17) : annoncées seulement si rien d'autre n'arrive avec.
        if let kind = (value(entry, "bDeviceClass") as? NSNumber)?.intValue, kind == 9 || kind == 17 { return adapter }
        let name = (value(entry, "USB Product Name") as? String ?? value(entry, "kUSBProductString") as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Appareil USB" : name
    }
    nonisolated private static let adapter = "Adaptateur USB"
    /// Un adaptateur en amène plusieurs d'un coup : on les annonce ensemble.
    private func usb(_ name: String) {
        guard filter.accept(name, now: now) else { return }
        plugged.append(name)
        burst?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.plugged.isEmpty else { return }
            let real = self.plugged.filter { $0 != Self.adapter }, first = real.first ?? Self.adapter, more = max(0, real.count - 1)
            self.plugged = []
            let notice = Notice(kind: .device, symbol: Gadget.symbol(first, .usb), title: first, value: more == 0 ? "Branché" : more == 1 ? "et un autre appareil" : "et \(more) autres appareils", arrival: .plugged)
            self.lastUSB = (notice.id, self.now)
            self.onArrival(notice)
        }
        burst = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }
    /// Un disque a un vrai nom et de la place : c'est plus parlant que celui de sa puce.
    private func mounted(_ url: URL) {
        guard Self.external(url) else { return }
        let values = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeAvailableCapacityKey])
        let name = values?.volumeName ?? url.lastPathComponent, free = values?.volumeAvailableCapacity.map { freeText(Int64($0)) } ?? "Branché"
        if let last = lastUSB, now - last.time < 10 {
            lastUSB = nil
            onDetail(last.id) { $0.symbol = "externaldrive.fill"; $0.title = name; $0.value = free }
        } else if filter.accept(name, now: now) {
            onArrival(Notice(kind: .device, symbol: "externaldrive.fill", title: name, value: free, arrival: .plugged))
        }
    }
    /// Un vrai disque externe : ni une image disque ouverte, ni un dossier du réseau.
    nonisolated static func external(_ url: URL) -> Bool {
        guard let session = DASessionCreate(nil), let disk = DADiskCreateFromVolumePath(nil, session, url as CFURL), let info = DADiskCopyDescription(disk) as? [String: Any] else { return false }
        let way = info[kDADiskDescriptionDeviceProtocolKey as String] as? String ?? ""
        return info[kDADiskDescriptionDeviceInternalKey as String] as? Bool != true && !way.isEmpty && !way.lowercased().contains("virtual") && !way.lowercased().contains("image")
    }

    // MARK: Sans fil

    nonisolated static func wirelessName(_ entry: io_object_t) -> String? {
        guard (value(entry, "Transport") as? String ?? "").lowercased().contains("bluetooth"),
              let name = value(entry, "Product") as? String, !name.isEmpty else { return nil }
        return name
    }
    func wireless(_ name: String, _ way: Gadget.Way) {
        guard filter.accept(name, now: now) else { return }
        let notice = Notice(kind: .device, symbol: Gadget.symbol(name, way), title: name, value: "Connecté", arrival: .wireless)
        onArrival(notice)
        // La batterie se fait un peu attendre après la connexion.
        for delay in [0.2, 2.0] {
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let level = Self.level(name) else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.onDetail(notice.id) { $0.level = level } } }
            }
        }
    }
    nonisolated static func level(_ name: String) -> Double? {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPBluetoothDataType"]
        process.standardOutput = pipe; process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Gadget.battery(of: name, in: data)
    }

    // MARK: Son

    private var gear: [Sound.Gear]?
    /// Tout casque, micro ou enceinte qui apparaît, même s'il ne devient pas la sortie du son.
    func audio(_ list: [Sound.Gear]) {
        let old = gear
        gear = list
        guard let old else { return }
        old.forEach { filter.present($0.name, now: now) }
        for new in list where !old.contains(new) {
            if new.way == .wireless { wireless(new.name, .audio) }
            else if filter.accept(new.name, now: now) { onArrival(Notice(kind: .device, symbol: Gadget.symbol(new.name, .audio), title: new.name, value: "Branché", arrival: .plugged)) }
        }
    }

    // MARK: Écrans

    private static func number(_ screen: NSScreen) -> UInt32 { (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
    private func screensChanged() {
        let old = screens
        screens = Set(NSScreen.screens.map(Self.number))
        guard let new = NSScreen.screens.first(where: { !old.contains(Self.number($0)) && $0 != Screen.notched }), filter.accept(new.localizedName, now: now) else { return }
        let scale = new.backingScaleFactor
        onArrival(Notice(kind: .device, symbol: "display", title: new.localizedName, value: "\(Int(new.frame.width * scale)) × \(Int(new.frame.height * scale))", arrival: .screen))
    }

    /// Pour les essais : ce qui serait reconnu en ce moment. Rien n'est annoncé.
    static func report() -> String {
        var lines: [String] = []
        for (kind, read) in [("IOUSBHostDevice", usbName), ("IOHIDDevice", wirelessName)] {
            var iterator: io_iterator_t = 0, total = 0, names: [String] = []
            if IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(kind), &iterator) == KERN_SUCCESS { each(iterator) { total += 1; if let name = read($0) { names.append(name) } }; IOObjectRelease(iterator) }
            lines.append("\(kind) : \(total) vus, \(names.count) retenus")
        }
        for url in FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil) ?? [] { lines.append("\(url.path) : \(external(url) ? "disque externe" : "ignoré")") }
        let names = ["airpods max", "airpods pro", "airpods", "iphone", "ipad", "trackpad", "clavier", "souris", "manette", "enceinte", "casque", "microphone", "webcam", "imprimante", "ethernet", "ssd", "x"]
        let missing = (names.flatMap { [Gadget.symbol($0, .usb), Gadget.symbol($0, .wireless)] } + ["display", "bolt.fill"]).filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
        lines.append("dessins manquants : \(missing.isEmpty ? "aucun" : Set(missing).joined(separator: ", "))")
        return lines.joined(separator: "\n")
    }
}
