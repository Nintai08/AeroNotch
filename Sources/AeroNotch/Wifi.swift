import AppKit
import CoreLocation
import CoreWLAN
import Network
import NotchCore

/// Une connexion au Wi-Fi ou à l'Ethernet : son nom, public ou privé, et un test très rapide.
@MainActor
final class Wifi: NSObject, CLLocationManagerDelegate {
    var onArrival: (Notice, @escaping () -> Void) -> Void = { _, _ in }
    var onDetail: (UUID, Double, (inout Notice) -> Void) -> Void = { _, _, _ in }
    /// Masquée ou couverte par un jeu : inutile de tester.
    var free: () -> Bool = { false }

    private var links: [NWInterface.InterfaceType: Link] = [.wifi: Link(), .wiredEthernet: Link()]
    private var monitors: [NWPathMonitor] = [], settle: [NWInterface.InterfaceType: DispatchWorkItem] = [:]
    private var test: Task<Void, Never>?
    private let location = CLLocationManager()
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    /// Apple cache le nom du Wi-Fi aux apps qui n'ont pas la localisation. La position elle-même n'est jamais demandée.
    func start(ask: Bool) {
        if ask, location.authorizationStatus == .notDetermined { location.delegate = self; location.requestWhenInUseAuthorization() }
        for kind in [NWInterface.InterfaceType.wifi, .wiredEthernet] {
            let monitor = NWPathMonitor(requiredInterfaceType: kind)
            monitor.pathUpdateHandler = { [weak self] path in MainActor.assumeIsolated { self?.changed(kind, path) } }
            monitor.start(queue: .main)
            monitors.append(monitor)
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if let self { for kind in self.links.keys { self.links[kind]?.woke(now: self.now) } } } }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}
    var canAskName: Bool { location.authorizationStatus != .authorizedAlways }

    private func changed(_ kind: NWInterface.InterfaceType, _ path: NWPath) {
        settle[kind]?.cancel()
        // L'adresse et la box arrivent en plusieurs fois.
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let place = path.status == .satisfied ? Link.Place(name: kind == .wifi ? Self.name : nil, gateways: Set(path.gateways.map { "\($0)" })) : nil
            guard self.links[kind]?.change(place, now: self.now) == true, self.free() else { return }
            self.connected(kind, share: .of(gateways: place?.gateways ?? [], expensive: path.isExpensive), none: path.isConstrained)
        }
        settle[kind] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (path.status == .satisfied ? 0.4 : 0), execute: work)
    }
    static var name: String? { CWWiFiClient.shared().interface()?.ssid() }
    /// Sans mot de passe, tout le monde peut s'y connecter. nil : inconnu.
    static var isPublic: Bool? {
        switch CWWiFiClient.shared().interface()?.security() {
        case nil, .unknown: nil
        case .some(.none), .OWE, .oweTransition: true
        default: false
        }
    }

    /// Montre la connexion, puis la teste. `share` : partage de connexion d'un téléphone, avec un test plus léger. `none` : mode données réduites.
    func connected(_ kind: NWInterface.InterfaceType, share: Share = .none, none: Bool = false) {
        test?.cancel()
        let wifi = kind == .wifi, phone = share != .none
        let plain = share == .apple ? "Partage iPhone" : share == .other ? "Partage de connexion" : wifi ? "Wi-Fi connecté" : "Ethernet connecté"
        var notice = Notice(kind: .device, symbol: phone ? "personalhotspot" : wifi ? "wifi" : "network", title: (wifi ? Self.name : nil) ?? plain, value: "Vérification…", arrival: phone ? .hotspot : .network)
        notice.net = .init(isPublic: wifi && !phone ? Self.isPublic : nil, share: share, testing: true)
        let id = notice.id
        onArrival(notice) { NSWorkspace.shared.open(Probe.page) }
        test = Task { [weak self] in
            var reach = Probe.Reach.offline
            // Juste après la connexion, les premières demandes peuvent se perdre.
            for attempt in 0..<4 where !Task.isCancelled {
                reach = await Probe.reach()
                if reach != .offline { break }
                try? await Task.sleep(for: .seconds(attempt == 0 ? 0.4 : 0.9))
            }
            guard let self, !Task.isCancelled else { return }
            switch reach {
            case .offline:
                self.onDetail(id, 5) { $0.arrival = .warning; $0.symbol = wifi && !phone ? "wifi.exclamationmark" : $0.symbol; $0.value = "Connecté, mais sans Internet"; $0.net = nil }
            case .portal:
                self.onDetail(id, 25) { $0.arrival = .warning; $0.value = "Connexion demandée"; $0.net = .init(isPublic: true); $0.action = "Se connecter" }
                // On attend que la page soit remplie, puis on reprend le test.
                for _ in 0..<60 {
                    try? await Task.sleep(for: .seconds(3))
                    if Task.isCancelled { return }
                    if await Probe.reach() == .online { if self.free() { self.connected(kind, share: share, none: none) }; return }
                }
            case .online:
                let ping = await Probe.ping()
                if Task.isCancelled { return }
                self.onDetail(id, 4) { $0.net?.ping = ping }
                let speed = none ? nil : await Probe.speed(limit: phone ? 4_000_000 : 25_000_000) { live in self.onDetail(id, 4) { $0.net?.mbps = live } }
                if Task.isCancelled { return }
                self.onDetail(id, 4.5) {
                    $0.net?.mbps = speed; $0.net?.testing = false
                    let kind = share == .apple ? "Partage iPhone" : share == .other ? "Partage de téléphone" : $0.net?.isPublic == true ? "Public" : $0.net?.isPublic == false ? "Privé" : "Internet"
                    // Sans le nom du réseau, le titre dit déjà que c'est un partage.
                    let known = phone && $0.title == plain
                    $0.value = speed.map { known ? speedWord($0).prefix(1).uppercased() + speedWord($0).dropFirst() : "\(kind), \(speedWord($0))" } ?? (known ? "Connecté" : kind)
                }
            }
        }
    }
}

/// Les mesures. Les serveurs sont ceux d'Apple, les mêmes que macOS utilise pour ses propres vérifications.
enum Probe {
    enum Reach: Equatable { case online, portal, offline }
    /// Une page qui répond « Success ». Un réseau qui veut une connexion répond autre chose à la place.
    nonisolated(unsafe) static var page = URL(string: "http://captive.apple.com/hotspot-detect.html")!
    private static let small = URL(string: "https://mensura.cdn-apple.com/api/v1/gm/small")!, large = URL(string: "https://mensura.cdn-apple.com/api/v1/gm/large")!
    private static var settings: URLSessionConfiguration {
        let c = URLSessionConfiguration.ephemeral
        c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData; c.timeoutIntervalForRequest = 3; c.waitsForConnectivity = false; c.httpShouldSetCookies = false
        return c
    }

    static func reach() async -> Reach {
        let session = URLSession(configuration: settings, delegate: Stay(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, answer) = try? await session.data(from: page), let http = answer as? HTTPURLResponse else { return .offline }
        return http.statusCode == 200 && String(decoding: data.prefix(400), as: UTF8.self).contains("Success") ? .online : .portal
    }
    /// Une redirection suffit à savoir : on ne suit pas l'adresse donnée par un réseau inconnu.
    private final class Stay: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }

    /// L'aller-retour le plus court, une fois la connexion ouverte.
    static func ping() async -> Int? {
        let watch = Times(), session = URLSession(configuration: settings, delegate: watch, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        for _ in 0..<4 { _ = try? await session.data(from: small) }
        return watch.best.map { max(1, Int(($0 * 1000).rounded())) }
    }
    private final class Times: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let lock = NSLock()
        private var all: [Double] = []
        var best: Double? { lock.withLock { all.min() } }
        func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
            guard let t = metrics.transactionMetrics.last, let from = t.requestEndDate ?? t.requestStartDate, let to = t.responseStartDate, to > from else { return }
            lock.withLock { all.append(to.timeIntervalSince(from)) }
        }
    }

    /// Télécharge pendant une seconde et demie au plus, sur quatre connexions, sans rien garder.
    static func speed(limit: Int, _ live: @escaping @MainActor (Double) -> Void) async -> Double? {
        let count = Counter(), sessions = (0..<4).map { _ in URLSession(configuration: settings, delegate: count, delegateQueue: nil) }
        defer { sessions.forEach { $0.invalidateAndCancel() } }
        sessions.forEach { $0.dataTask(with: large).resume() }
        var flow = Flow(), begin: Double?, shown = 0.0
        let start = ProcessInfo.processInfo.systemUptime
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
            let now = ProcessInfo.processInfo.systemUptime, bytes = count.total
            if bytes == 0 { if now - start > 3 { return nil }; continue }
            if begin == nil { begin = now }
            flow.add(bytes, at: now)
            if now - shown > 0.15, let speed = flow.mbps { shown = now; await live(speed) }
            if bytes >= limit || now - (begin ?? now) > 1.5 { break }
        }
        return flow.mbps
    }
    private final class Counter: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        private let lock = NSLock()
        private var bytes = 0
        var total: Int { lock.withLock { bytes } }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) { lock.withLock { bytes += data.count } }
    }
}
