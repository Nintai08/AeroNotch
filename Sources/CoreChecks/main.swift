import CoreGraphics
import Foundation
import NotchCore

var failures = 0, count = 0
func check(_ name: String, _ ok: Bool) { count += 1; if !ok { failures += 1; print("✗ \(name)") } }

// Quand s'agrandir
var b = Brain()
check("au repos sans musique", b.face(at: 0) == .idle)
let one = Track(title: "Un", artist: "A", duration: 200, elapsed: 0, at: 10)
b.receive(one, now: 10)
check("un morceau qui démarre est annoncé", b.face(at: 10.1) == .announce)
check("puis redevient petit", b.face(at: 14.1) == .compact)
check("le prochain changement est la fin de l'annonce", b.nextChange(after: 11) == 14)
var paused = one; paused.playing = false
b.receive(paused, now: 20)
check("en pause, il ne clignote pas", b.face(at: 20.5) == .compact)
check("puis disparaît vite", b.face(at: 21.3) == .idle)
b.receive(one, now: 40)
check("la reprise du même morceau n'est pas annoncée", b.face(at: 40.1) == .compact)
b.receive(paused, now: 50); b.receive(one, now: 900)
check("sauf longtemps après", b.face(at: 900.1) == .announce)
b.receive(Track(title: "Deux", playing: false), now: 910)
check("un morceau changé en pause n'est pas annoncé", b.face(at: 910.1) != .announce)
b.receive(Track(title: "Trois"), now: 920)
b.hovering = true
check("la souris passe avant l'annonce", b.face(at: 920.1) == .open)
b.writing = true; b.hovering = false
check("une note en cours reste ouverte", b.face(at: 999) == .note)
b.writing = false; b.covered = true
check("rien par-dessus un jeu", b.face(at: 920.1) == .idle)
b.covered = false; b.notify(now: 930)
check("alerte visible", b.face(at: 930.1) == .notice)
check("alerte courte", b.face(at: 933) == .compact)
b.receive(nil, now: 940)
check("lecteur fermé", b.face(at: 940.1) == .idle)

var flicker = Brain()
let four = Track(title: "Quatre"); var held = four; held.playing = false
flicker.receive(four, now: 0); flicker.receive(held, now: 0.1); flicker.receive(four, now: 0.3)
check("une micro-pause ne coupe pas l'annonce", flicker.face(at: 0.2) == .announce && flicker.face(at: 3.9) == .announce)
check("et ne la relance pas", flicker.face(at: 4.1) == .compact)

flicker.receive(held, now: 700); flicker.receive(four, now: 1400); flicker.receive(held, now: 1400.5)
check("une vraie pause coupe l'annonce", flicker.face(at: 1402) == .idle)
var film = Brain(); film.watching = true; film.receive(Track(title: "Film"), now: 0)
check("une vidéo en plein écran est annoncée", film.face(at: 1) == .announce)
check("puis se fait oublier", film.face(at: 5) == .idle)
film.watching = false
check("et revient dans une fenêtre", film.face(at: 5) == .compact)

// Lecture de l'assistant
func line(_ s: String) -> (track: Track?, art: Data?)? { Track.parse(Data(s.utf8)) }
let parsed = line(#"{"playing":1,"rate":1,"title":" Un ","artist":"A","app":"x","artKey":"k","duration":214,"elapsed":4,"at":100,"art":"aGk="}"#)
check("titre nettoyé", parsed?.track?.title == "Un")
check("pochette décodée", parsed?.art == Data("hi".utf8))
check("lecture à vitesse 0 = pause", line(#"{"playing":1,"rate":0,"title":"Un"}"#)?.track?.playing == false)
check("sans titre = rien", line(#"{"playing":0,"title":""}"#).map { $0.track == nil } == true)
check("un film sans titre compte", line(#"{"playing":1,"rate":1,"title":"","app":"x"}"#)?.track?.app == "x")
check("ligne abîmée ignorée", line("{oups") == nil)
check("position qui avance", parsed?.track?.position(at: 110) == 14)
check("position bornée à la durée", parsed?.track?.position(at: 9999) == 214)
check("durée courte", clock(187) == "3:07")
check("durée longue", clock(3765) == "1:02:45")
check("durée absurde", clock(.nan) == "0:00")

// Couleurs
func fill(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ n: Int) -> [UInt8] { (0..<n).flatMap { _ in [r, g, b, 255] } }
let blue = Palette.dominant(fill(20, 60, 220, 60) + fill(128, 128, 128, 200))
check("le bleu gagne contre le gris", blue.map { $0.b > $0.r && $0.b > $0.g } == true)
check("pochette grise : pas de couleur", Palette.dominant(fill(90, 90, 90, 400)) == nil)
let c = RGB(0.2, 0.6, 0.4), back = RGB(h: c.hsb.h, s: c.hsb.s, b: c.hsb.b)
check("aller-retour des couleurs", abs(back.r - c.r) < 0.001 && abs(back.g - c.g) < 0.001 && abs(back.b - c.b) < 0.001)
check("teinte sombre", Palette.deep(RGB(1, 0.9, 0.2)).hsb.b <= 0.34)
check("barres claires", Palette.bright(RGB(0.1, 0, 0.1)).hsb.b >= 0.95)

// Notifications, fichiers, minuteur
var n = Brain()
n.receive(one, now: 0); n.message(now: 1)
check("une notification passe avant l'annonce", n.face(at: 1.1) == .message)
check("puis la musique revient", n.face(at: 7) == .compact)
n.message(now: 10); n.holding = true
check("la souris retient la notification", n.face(at: 30) == .message)
n.dismissMessage()
check("fermée, elle s'en va", n.face(at: 30) == .compact)
check("elle accepte les notifications", n.acceptsMessages)
n.hovering = true
check("panneau ouvert : laissée à macOS", !n.acceptsMessages)
n.dropping = true
check("un fichier passe avant le panneau", n.face(at: 30) == .drop)
n.covered = true
check("jeu : laissée à macOS", !n.acceptsMessages && n.face(at: 30) == .idle)
var t = Brain(); t.timing = true
check("un minuteur seul se voit", t.face(at: 0) == .compact)

var minute = Countdown(minutes: 25, now: 100)
check("minuteur au départ", minute.text(at: 100) == "25:00")
check("il descend", minute.text(at: 160.2) == "24:00")
minute.toggle(now: 160)
check("en pause il s'arrête", minute.paused && minute.text(at: 900) == "24:00" && !minute.finished(at: 9999))
minute.toggle(now: 1000)
check("et repart d'où il était", minute.remaining(at: 1000) == 1440 && minute.ends == 2440)
minute.add(minutes: 5, now: 1000)
check("cinq minutes de plus", minute.remaining(at: 1000) == 1740 && minute.fraction(at: 1000) == 1)
check("la fin", minute.finished(at: 2740) && !minute.finished(at: 2739))
check("gardé sur le disque", (try? JSONDecoder().decode(Countdown.self, from: JSONEncoder().encode(minute))) == minute)

// Masquer
var h = Brain(); h.receive(one, now: 0); h.hovering = true; h.hide()
check("masquée tout de suite", h.face(at: 0.1) == .idle && !h.hovering)
h.receive(Track(title: "Autre"), now: 5); h.notify(now: 5)
check("rien ne la fait revenir", h.face(at: 5.1) == .idle && !h.acceptsMessages)
h.hovering = true
check("sauf la souris", h.face(at: 6) == .open)
h.hovering = false
check("et elle reste revenue", h.face(at: 20) == .compact)

// Claude
func card(_ s: String) -> ClaudeSession? { ClaudeSession.parse(Data(s.utf8)) }
let busy = card(#"{"pid":12,"kind":"interactive","name":"App cyril","status":"busy","statusUpdatedAt":900000,"promptedAt":100000}"#)
check("il travaille depuis la demande", busy?.state == .working && busy?.text(at: 340) == "travaille depuis 4 min")
check("au repos depuis la fin", card(#"{"pid":12,"status":"idle","statusUpdatedAt":1000000,"promptedAt":100000,"cwd":"/x/Aero"}"#).map { $0.name == "Aero" && $0.text(at: 12100) == "au repos depuis 3 h 05" } == true)
check("au repos avec une commande derrière lui", card(#"{"pid":12,"status":"shell","statusUpdatedAt":5000,"promptedAt":2000}"#).map { $0.state == .idle && $0.since == 5 } == true)
check("il attend", card(#"{"pid":12,"status":"waiting"}"#)?.state == .waiting)
check("fiche abîmée ou autre genre", card("{") == nil && card(#"{"pid":12,"kind":"bg"}"#) == nil)
check("mémoire", memoryText(412 * 1_048_576) == "412 Mo" && memoryText(1_400_000_000) == "1,3 Go")
check("énergie", wattText(0.042) == "0,04 W" && wattText(1.26) == "1,3 W")
check("la famille", family(of: 2, parents: [2: 1, 3: 2, 4: 3, 5: 1]) == [2, 3, 4])
check("sans boucle", family(of: 2, parents: [2: 3, 3: 2]) == [2, 3])

// Ce qui se branche
var a = Arrivals()
check("un appareil s'annonce une fois", a.accept("Magic Mouse", now: 10) && !a.accept("Magic\u{A0}Mouse", now: 11))
check("rebranché plus tard, il revient", a.accept("Magic Mouse", now: 30))
a.woke(now: 40)
check("silence à la sortie de veille", !a.accept("Clavier", now: 43) && a.accept("Clavier", now: 60))
check("sans nom, rien", !a.accept("  ", now: 80))
check("les dessins", Gadget.symbol("AirPods Pro d’Essai", .audio) == "airpods.pro" && Gadget.symbol("DualSense Wireless Controller", .wireless) == "gamecontroller.fill" && Gadget.symbol("Truc", .usb) == "cable.connector" && Gadget.symbol("Truc", .audio) == "headphones")
let profile = Data(#"{"SPBluetoothDataType":[{"device_connected":[{"AirPods d’Essai":{"device_batteryLevelLeft":"79\u00a0%","device_batteryLevelRight":"78\u00a0%"}},{"Souris":{}}]}]}"#.utf8)
check("batterie du plus vide", Gadget.battery(of: "AirPods d'Essai", in: profile) == 0.78)
check("batterie inconnue", Gadget.battery(of: "Souris", in: profile) == nil && Gadget.battery(of: "Autre", in: profile) == nil && Gadget.battery(of: "x", in: Data()) == nil)
check("place libre", freeText(12_400_000_000) == "12 Go libres" && freeText(1_500_000_000_000) == "1,5 To libres" && freeText(300_000_000) == "300 Mo libres")

// Les alertes de performance
var w = Watch()
check("un pic de chaleur ne compte pas", w.next(Health(chip: 99), now: 0) == nil && w.next(Health(chip: 60), now: 20) == nil && w.next(Health(chip: 96), now: 40) == nil)
check("deux de suite, si", w.next(Health(chip: 96), now: 60) == .hot)
w.tell(.hot, now: 60)
check("pas deux fois de suite", w.next(Health(chip: 97), now: 80) == nil && w.next(Health(chip: 97), now: 1900) == .hot)
check("batterie d'abord", w.next(Health(free: 5_000_000_000, pressure: 4, percent: 9, plugged: false), now: 2000) == .battery)
check("branché, la batterie attend", w.next(Health(free: 5_000_000_000, pressure: 4, percent: 9), now: 2000) == .memory)
check("le disque", w.next(Health(free: 9_900_000_000, pressure: 2), now: 2000) == .disk && w.next(Health(free: 10_000_000_000), now: 2000) == nil)
w.tell(.hog("Unity"), now: 2000)
check("une app par jour", !w.due(.hog("Unity"), now: 80000) && w.due(.hog("Unity"), now: 90000) && w.due(.hog("Autre"), now: 2001))
check("une horloge reculée ne bloque rien", w.due(.hog("Unity"), now: 100))
var g = Brain(); g.notify(now: 0, during: 9); g.gripping = true
check("la souris retient l'alerte", g.face(at: 60) == .notice && !g.acceptsMessages)
g.dismissNotice()
check("elle part avec la souris", g.face(at: 60.1) == .idle)

let go: UInt64 = 1_073_741_824
check("le vrai responsable", culprit(["Unity": 19 * go, "node": go], of: 21 * go)?.name == "Unity")
check("personne en particulier", culprit(["Unity": 2 * go, "node": 2 * go], of: 6 * go) == nil && culprit(["node": 5000], of: 6000) == nil && culprit([:], of: go) == nil)

// Le son trop fort
var e = Ears()
check("il faut que ça dure", !e.hear(volume: 0.85, playing: true, now: 0) && !e.hear(volume: 0.85, playing: true, now: 5) && e.hear(volume: 0.85, playing: true, now: 10))
e.tell(now: 10)
check("pas de harcèlement", !e.hear(volume: 0.85, playing: true, now: 600) && e.hear(volume: 0.85, playing: true, now: 1211))
var f = Ears(); _ = f.hear(volume: 1, playing: true, now: 0)
check("à fond, plus vite", f.hear(volume: 1, playing: true, now: 5))
f.tell(now: 5); _ = f.hear(volume: 0.6, playing: true, now: 20); _ = f.hear(volume: 0.9, playing: true, now: 300)
check("remonté après avoir baissé", f.hear(volume: 0.9, playing: true, now: 311))
var q = Ears(); _ = q.hear(volume: 0.9, playing: false, now: 0)
check("rien ne joue, ou volume normal", !q.hear(volume: 0.9, playing: false, now: 60) && !q.hear(volume: 0.62, playing: true, now: 120))

// Le réseau
let home = Link.Place(name: "Maison", gateways: ["192.168.1.1"]), cafe = Link.Place(name: "Café", gateways: ["192.168.1.1"]), box = Link.Place(gateways: ["192.168.1.1", "fe80::1"])
var net = Link()
check("rien au lancement", !net.change(home, now: 0))
check("changer de réseau", net.change(cafe, now: 5) && !net.change(cafe, now: 6))
check("une micro-coupure ne compte pas", !net.change(nil, now: 10) && !net.change(cafe, now: 11))
check("un vrai retour, si", !net.change(nil, now: 20) && net.change(cafe, now: 26))
_ = net.change(nil, now: 30); net.woke(now: 100)
check("sortie de veille : silence", !net.change(cafe, now: 104))
_ = net.change(nil, now: 200); net.woke(now: 300)
check("sauf ailleurs", net.change(home, now: 304))
var late = Link(); _ = late.change(nil, now: 0)
check("connecté après le lancement", late.change(Link.Place(gateways: ["192.168.1.1"]), now: 9))
check("la box se complète sans nouvelle annonce", !late.change(box, now: 10))
var stream = Flow(); for i in 0...20 { let t = Double(i) * 0.1; stream.add(t < 0.15 ? 0 : Int((t - 0.2) * 12_500_000), at: t) }
check("débit sans le démarrage", stream.mbps.map { abs($0 - 100) < 0.5 } == true && Flow().mbps == nil)
check("débit écrit", speedText(7.44) == ("7,4", "Mb/s") && speedText(240.4) == ("240", "Mb/s") && speedText(1200) == ("1,2", "Gb/s"))
check("un casque qui change de mode", { var a = Arrivals(); a.present("AirPods", now: 50); return !a.accept("AirPods", now: 51) && a.accept("AirPods", now: 57) }())

check("partage d'iPhone", Share.of(gateways: ["172.20.10.1:0", "fe80::1%en0"], expensive: false) == .apple && Share.of(gateways: ["172.20.10.1"], expensive: true) == .apple)
check("pas l'adresse d'à côté", Share.of(gateways: ["172.20.10.14:0"], expensive: false) == .none && Share.of(gateways: ["192.168.1.1:0"], expensive: false) == .none)
check("autre téléphone", Share.of(gateways: ["192.168.43.1:0"], expensive: true) == .other)

// Les Claude actifs passent après tout le reste
do {
    var c = Brain(); c.claudes = 2
    check("montrés quand il n'y a rien", c.face(at: 0) == .claude)
    c.receive(one, now: 10)
    check("la musique d'abord", c.face(at: 11) == .announce && c.face(at: 20) == .compact)
    var pausedOne = one; pausedOne.playing = false; c.receive(pausedOne, now: 30)
    check("de retour en pause", c.face(at: 40) == .claude)
    c.timing = true; check("le minuteur d'abord", c.face(at: 41) == .compact); c.timing = false
    c.notify(now: 50); check("les alertes d'abord", c.face(at: 51) == .notice)
    c.message(now: 60); check("les notifications d'abord", c.face(at: 61) == .message)
    c.covered = true; check("pas par-dessus un jeu", c.face(at: 70) == .idle); c.covered = false
    c.hide(); check("ni quand elle est masquée", c.face(at: 80) == .idle)
    c.hovering = true; c.hovering = false; c.claudes = 0; check("plus aucun : rien", c.face(at: 90) == .idle)
}

// Volume et luminosité
do {
    check("crans", stepped(0.5, up: true) == 0.5625 && stepped(0.5, up: false) == 0.4375 && stepped(0.5, up: true, fine: true) == 0.515625)
    check("entre deux crans", stepped(0.33, up: true) == 0.375 && stepped(0.33, up: false) == 0.3125)
    check("les bouts", stepped(1, up: true) == 1 && stepped(0.99, up: true) == 1 && stepped(0, up: false) == 0 && stepped(0.02, up: false) == 0)
    check("un cran arrondi par l'appareil", stepped(0.5624, up: true) == 0.625 && stepped(0.5626, up: false) == 0.5)
    check("touches", MediaKey.parse(0x00000A00)?.key == .volumeUp && MediaKey.parse(0x00030B00).map { $0.key == .brightnessDown && !$0.down } == true && MediaKey.parse(0x00100A00) == nil)
    var b = Brain(); b.claudes = 1; b.notify(now: 0, during: 9); b.level(now: 1)
    check("le niveau passe devant, puis s'en va", b.face(at: 1.1) == .level && b.face(at: 10.4) == .notice && b.face(at: 10.6) == .claude)
    b.hovering = true; check("même l'encoche ouverte", b.acceptsLevels && b.face(at: 1.2) == .level && b.face(at: 3) == .open)
    b.writing = true; check("mais pas pendant une note", !b.acceptsLevels && b.face(at: 1.2) == .note); b.writing = false
    b.hovering = false; b.covered = true; check("ni sous un jeu", !b.acceptsLevels)
}

// Notifications en rafale
do {
    var q = Turns<String>()
    q.add("un", now: 0); check("la première tout de suite", q.next(now: 0, free: true) == "un")
    q.add("deux", now: 0.4); q.add("trois", now: 0.5)
    check("les suivantes attendent leur tour", q.next(now: 1, free: true) == nil && q.next(now: 2.9, free: true) == "deux" && q.next(now: 3, free: true) == nil)
    check("rien ne passe pendant qu'on lit", q.next(now: 9, free: false) == nil && q.next(now: 9, free: true) == "trois" && q.isEmpty)
    q.add("vieille", now: 10); check("trop tard", q.next(now: 60, free: true) == nil && q.isEmpty)
    for i in 0..<12 { q.add("\(i)", now: 100) }; check("pas plus de huit", q.next(now: 100, free: true) == "4")
}

// Notifications de l'iPhone
do {
    let phone = origin(of: "Snapchat, Camille, Tu viens ?, depuis l’iPhone", title: "Camille", subtitle: "", body: "Tu viens ?")
    check("une notification de l'iPhone", phone == ("Snapchat", true))
    check("une du Mac", origin(of: "Discord, Camille, Tu viens ?", title: "Camille", subtitle: "", body: "Tu viens ?") == ("Discord", false))
    check("un texte qui finit par iPhone", origin(of: "Mail, Offre, Écrit depuis l’iPhone", title: "Offre", subtitle: "", body: "Écrit depuis l’iPhone") == ("Mail", false))
    check("sans titre, et en anglais", origin(of: "Uber, Your ride is here, from iPhone", title: "", subtitle: "", body: "Your ride is here") == ("Uber", true))
    check("teinte stable", hue(of: "Snapchat") == hue(of: "Snapchat") && hue(of: "Snapchat") != hue(of: "Uber") && (0..<1).contains(hue(of: "été 🎉")))
}

// Notifications d'un site
do {
    func name(_ sub: String, _ body: String = "Salut") -> String? { Site.find(app: "Google Chrome", subtitle: sub, body: body)?.name }
    check("le site plutôt que Chrome", name("www.snapchat.com") == "Snapchat" && name("play.geforcenow.com") == "GeForce NOW" && name("mail.google.com") == "Gmail")
    check("un site inconnu", name("actus.exemple.fr") == "Exemple" && name("shop.exemple.co.uk") == "Exemple" && Site(host: "actus.exemple.fr").known == false)
    check("l'adresse dans le texte", name("", "Salut\nwww.snapchat.com") == "Snapchat")
    check("pas une adresse", name("Ton colis est arrivé.") == nil && name("192.168.1.1") == nil && name("mac.local") == nil && name("localhost") == nil && name("a b.com") == nil)
    check("une app ordinaire reste elle-même", Site.find(app: "Mail", subtitle: "www.snapchat.com", body: "") == nil)
    check("le texte sans l'adresse", Site.clean("Salut\nwww.snapchat.com") == "Salut" && Site.clean("snapchat.com") == "" && Site.clean("Va voir snapchat.com") == "Va voir snapchat.com")
    let html = #"<link rel="icon" sizes="48x48" href="/f.png"/><link rel=icon type="image/svg+xml" href="/f.svg"><link rel="mask-icon" href="/m.png"><link rel="apple-touch-icon" sizes="57x57" href="/57.png"><link sizes='180x180' rel='apple-touch-icon' href='https://cdn.a.fr/180.png?a=1&amp;b=2'><meta content="Mon Site" property="og:site_name">"#
    check("le meilleur logo d'abord", Site.logos(in: html, base: URL(string: "https://a.fr/x/")!).map(\.absoluteString) == ["https://cdn.a.fr/180.png?a=1&b=2", "https://a.fr/57.png", "https://a.fr/f.png"])
    check("le nom du site", Site.title(in: html) == "Mon Site" && Site.title(in: "<p>rien</p>") == nil)
}

// Le son et la lumière d'abord
do {
    let song = Track(title: "Un", artist: "B", playing: true)
    var b = Brain(); b.level(now: 0); b.receive(song, now: 0.5)
    check("un morceau attend la fin du réglage", b.face(at: 0.6) == .level && b.face(at: 1.6) == .announce && b.face(at: 5.4) == .announce && b.face(at: 5.6) == .compact)
    b = Brain(); b.receive(song, now: 0); b.level(now: 1); b.level(now: 2)
    check("un morceau interrompu garde son temps", b.face(at: 3.4) == .level && b.face(at: 3.6) == .announce && b.face(at: 6.4) == .announce && b.face(at: 6.6) == .compact)
    b = Brain(); b.level(now: 0); b.message(now: 1); b.level(now: 1.2)
    check("une notification aussi", b.face(at: 2.6) == .level && b.face(at: 2.8) == .message && b.face(at: 8.1) == .message && b.face(at: 8.3) == .idle)
    b = Brain(); b.level(now: 0); b.sliding = true
    check("tenue, la barre reste", b.face(at: 60) == .level); b.sliding = false; check("lâchée, elle s'en va", b.face(at: 60) == .idle)
    b.hide(); b.level(now: 70); check("masquée, elle ne revient pas pour ça", b.face(at: 70.5) == .idle)
}

// Les gestes du trackpad, joués par de faux doigts (120 images par seconde)
do {
    typealias E = Gestures.Event
    /// Des touches et des glissés l'un après l'autre : d'où, vers où, combien de temps, et la pause avant.
    func play(_ g: inout Gestures, _ steps: [(from: (Double, Double), to: (Double, Double), time: Double, wait: Double)], fingers: Int = 1, width: Double = 8) -> [E] {
        var now = 10.0, out: [E] = []
        for s in steps {
            now += s.wait
            let n = max(2, Int(s.time * 120))
            for i in 0..<n { let p = Double(i) / Double(n - 1); out += g.frame((0..<fingers).map { Finger(id: Int32($0 + 1), x: s.from.0 + (s.to.0 - s.from.0) * p + Double($0) * 0.2, y: s.from.1 + (s.to.1 - s.from.1) * p, width: width) }, now: now + s.time * p) }
            now += s.time
            out += g.frame([], now: now)
        }
        return out
    }
    func tap(_ x: Double, _ y: Double, wait: Double = 0.12, time: Double = 0.08) -> (from: (Double, Double), to: (Double, Double), time: Double, wait: Double) { ((x, y), (x + 0.004, y), time, wait) }
    /// Comme au départ : deux touches dans les coins, glissés aux bords.
    let simple = Set(Place.all.filter { $0.way == ($0.zone.isCorner ? .twice : .slide) })
    func fresh(_ live: Set<Place>? = nil) -> Gestures { var g = Gestures(); g.live = live ?? simple; return g }
    var g = fresh()
    check("double touche dans chaque coin", play(&g, [tap(0.05, 0.95), tap(0.06, 0.93)]) == [.tap(.topLeft)] && play(&g, [tap(0.95, 0.95), tap(0.95, 0.95)]) == [.tap(.topRight)]
        && play(&g, [tap(0.04, 0.06), tap(0.05, 0.06)]) == [.tap(.bottomLeft)] && play(&g, [tap(0.96, 0.05), tap(0.96, 0.05)]) == [.tap(.bottomRight)])
    check("une seule touche ne fait rien", play(&g, [tap(0.05, 0.95)]).isEmpty); g = fresh()
    check("trop espacées, non plus", play(&g, [tap(0.05, 0.95), tap(0.05, 0.95, wait: 0.6)]).isEmpty); g = fresh()
    check("deux coins différents non plus", play(&g, [tap(0.05, 0.95), tap(0.95, 0.95)]).isEmpty); g = fresh()
    check("un doigt posé longtemps non plus", play(&g, [tap(0.05, 0.95, time: 0.5), tap(0.05, 0.95, time: 0.5)]).isEmpty)
    check("au milieu, rien", play(&g, [tap(0.5, 0.5), tap(0.5, 0.5)]).isEmpty)
    check("quatre touches font deux fois, pas trois", play(&g, Array(repeating: tap(0.05, 0.95), count: 4)) == [.tap(.topLeft), .tap(.topLeft)])
    check("à deux doigts, c'est à macOS", play(&g, [tap(0.05, 0.95), tap(0.05, 0.95)], fingers: 2).isEmpty)

    let up = play(&g, [((0.98, 0.2), (0.97, 0.9), 0.5, 1)])
    var last = 0.0; for case .move(.right, let by, _) in up { last = by }
    check("glisser vers le haut sur le bord droit", up.first.map { if case .begin(.right, _) = $0 { true } else { false } } == true && up.last == .end(.right) && last > 0.7 && last < 0.86)
    let down = play(&g, [((0.02, 0.8), (0.02, 0.3), 0.4, 1)]); var low = 0.0; for case .move(.left, let by, _) in down { low = by }
    check("vers le bas sur le bord gauche", low < -0.45 && down.last == .end(.left))
    let flat = play(&g, [((0.3, 0.97), (0.7, 0.96), 0.4, 1)]); check("le long du haut", flat.last == .end(.top))
    check("traverser le bord ne règle rien", play(&g, [((0.02, 0.5), (0.5, 0.55), 0.3, 1)]).isEmpty)
    check("partir du milieu vers le bord non plus", play(&g, [((0.6, 0.3), (0.99, 0.9), 0.4, 1)]).isEmpty)
    check("faire défiler au bord non plus", play(&g, [((0.78, 0.3), (0.78, 0.9), 0.4, 1)], fingers: 2).isEmpty)
    check("une paume non plus", play(&g, [((0.98, 0.2), (0.98, 0.9), 0.5, 1)], width: 24).isEmpty)
    // Partir d'un coin en longeant le bord, c'est un glissé, pas une touche.
    check("un glissé peut partir d'un coin", play(&g, [((0.98, 0.04), (0.98, 0.8), 0.4, 1)]).last == .end(.right))
    g.live = [Place(.topLeft, .twice)]
    check("un endroit sans action reste tranquille", play(&g, [((0.98, 0.2), (0.98, 0.9), 0.5, 1), tap(0.95, 0.95), tap(0.95, 0.95)]).isEmpty && play(&g, [tap(0.05, 0.95), tap(0.05, 0.95)]) == [.tap(.topLeft)])
    g = fresh(); _ = g.frame([Finger(x: 0.98, y: 0.3)], now: 0); _ = g.frame([Finger(x: 0.98, y: 0.5)], now: 0.1)
    check("un clic arrête le glissé", g.cancel() == [.end(.right)] && g.frame([Finger(x: 0.98, y: 0.7)], now: 0.2).isEmpty && g.frame([], now: 0.3).isEmpty)
    g = fresh(); _ = play(&g, [tap(0.05, 0.95)]); _ = g.cancel(); check("un double clic appuyé n'est pas une double touche", play(&g, [tap(0.05, 0.95, wait: 0.05)]).isEmpty)

    // Trois touches, et deux touches là où trois existent
    let both: Set<Place> = [Place(.topLeft, .twice), Place(.topLeft, .thrice)], corner = tap(0.05, 0.95)
    g = fresh(both); check("trois touches font la triple, sans la double", play(&g, [corner, corner, corner]) == [.triple(.topLeft)] && g.waiting == nil)
    g = fresh(both); check("deux touches attendent la troisième", play(&g, [corner, corner]).isEmpty && g.waiting != nil)
    if let turn = g.waiting { check("elle ne vient pas : c'étaient deux touches", g.expire(turn) == [.tap(.topLeft)] && g.waiting == nil && g.expire(turn).isEmpty) }
    g = fresh(both); _ = play(&g, [corner, corner]); let asked = g.waiting ?? -1; _ = g.frame([Finger(x: 0.05, y: 0.95)], now: 20)
    check("un doigt reposé fait patienter", g.expire(asked).isEmpty && g.waiting == asked)
    check("s'il part ailleurs, c'étaient deux touches", g.frame([Finger(x: 0.4, y: 0.6)], now: 20.1) == [.tap(.topLeft)] && g.frame([], now: 20.2).isEmpty)
    g = fresh(both); check("deux touches puis un autre coin", play(&g, [corner, corner, tap(0.95, 0.05)]) == [.tap(.topLeft)])
    g = fresh(both); _ = play(&g, [corner, corner]); let clicked = g.waiting ?? -1; check("un clic annule l'attente", g.cancel().isEmpty && g.expire(clicked).isEmpty)
    g = fresh([Place(.topLeft, .thrice)]); check("trois touches seules : deux ne font rien", play(&g, [corner, corner]).isEmpty && g.waiting == nil && play(&g, [tap(0.05, 0.95, wait: 1), corner, corner]) == [.triple(.topLeft)])
    g = fresh(both); check("quatre touches font une triple, pas plus", play(&g, [corner, corner, corner, corner]) == [.triple(.topLeft)])
    // Deux touches contre un bord
    g = fresh([Place(.bottom, .twice), Place(.right, .twice), Place(.right, .slide)])
    check("deux touches en bas", play(&g, [tap(0.5, 0.04), tap(0.5, 0.04)]) == [.tap(.bottom)])
    check("deux touches à droite, et le glissé reste un glissé", play(&g, [tap(0.985, 0.5, wait: 1), tap(0.985, 0.5)]) == [.tap(.right)] && play(&g, [((0.98, 0.2), (0.98, 0.9), 0.5, 1)]).last == .end(.right))
    check("le coin passe avant le bord", play(&g, [tap(0.98, 0.04, wait: 1), tap(0.98, 0.04)]).isEmpty)
    check("un endroit se range et se relit", Place.all.count == 16 && Place.all.allSatisfy { Place(key: $0.key) == $0 } && Place(key: "topLeft") == nil)
}

// Ranger une fenêtre
do {
    let area = CGRect(x: 0, y: 33, width: 1471, height: 860), window = CGRect(x: 300, y: 200, width: 700, height: 500)
    let l = Tile.left.frame(of: window, in: area), r = Tile.right.frame(of: window, in: area), t = Tile.top.frame(of: window, in: area), b = Tile.bottom.frame(of: window, in: area)
    check("les moitiés se touchent et remplissent l'écran", l.maxX == r.minX && l.minX == area.minX && r.maxX == area.maxX && l.height == area.height && t.maxY == b.minY && t.minY == area.minY && b.maxY == area.maxY)
    let c = Tile.center.frame(of: window, in: area), big = Tile.center.frame(of: CGRect(x: 0, y: 0, width: 3000, height: 2000), in: area)
    check("centrer garde la taille, sans dépasser l'écran", c.size == window.size && abs(c.midX - area.midX) <= 1 && abs(c.midY - area.midY) <= 1 && area.contains(big))
}

// Outils
do {
    var s = Stopwatch(now: 100)
    s.lap(now: 110); s.lap(now: 125.5); s.toggle(now: 130)
    check("le chronomètre s'arrête", !s.running && s.elapsed(at: 999) == 30)
    check("les tours, le dernier d'abord", s.laps.map(\.time) == [15.5, 10] && s.laps.map(\.number) == [2, 1])
    s.toggle(now: 200); check("et repart d'où il était", s.elapsed(at: 205) == 35)
    s.toggle(now: 205); s.lap(now: 206); check("pas de tour à l'arrêt", s.marks.count == 2)
    check("centièmes", hundredths(64.27) == ("1:04", ",27") && hundredths(0) == ("0:00", ",00") && hundredths(3599.999) == ("59:59", ",99"))
    let mac: [String: Any] = ["Type": "InternalBattery", "Name": "InternalBattery-0", "Current Capacity": 39, "Max Capacity": 100, "Is Charging": true, "Is Present": true]
    let pods: [String: Any] = ["Type": "Accessory Source", "Name": "AirPods Pro #2 - Find My", "Accessory Category": "Headset", "Current Capacity": 98, "Max Capacity": 100, "Is Charging": false,
        "Combined Parts": [["Part Identifier": "Left", "Current Capacity": 91, "Max Capacity": 100], ["Part Identifier": "Right", "Current Capacity": 98, "Max Capacity": 100], ["Part Identifier": "Case", "Current Capacity": 12, "Max Capacity": 100]]]
    let cells = Cell.read([pods, mac])
    check("le Mac d'abord", cells.map(\.name) == ["MacBook", "AirPods Pro"] && cells[0].charging && cells[0].level == 39)
    check("l'écouteur le plus vide, pas le boîtier", cells[1].level == 91 && cells[1].symbol == "airpods.pro" && cells[1].parts.count == 3)
    let list = Data(#"{"SPBluetoothDataType":[{"device_connected":[{"AirPods Pro #2 - Find My":{"device_batteryLevelLeft":"98 %"}},{"Orochi V2":{"device_batteryLevelMain":"60 %","device_minorType":"Mouse"}},{"Sans pile":{}}],"device_not_connected":[{"Logi":{"device_batteryLevelMain":"50 %"}}]}]}"#.utf8)
    let all = Cell.merge(cells, Cell.read(bluetooth: list))
    check("chaque appareil une seule fois", all.map(\.name) == ["MacBook", "AirPods Pro", "Orochi V2"] && all[2].symbol == "computermouse.fill" && all[2].level == 60)
    check("rien de lisible, rien d'affiché", Cell.read([["Type": "Accessory Source"], [:]]).isEmpty && Cell.read(bluetooth: Data()).isEmpty)
    let ram = Memory(used: 12, total: 16, pressure: 2); check("mémoire", ram.part == 0.75 && ram.word == "Bien remplie" && Memory(used: 1, total: 0, pressure: 1).part == 0)
    check("ce qui a attendu", heldText([]) == "Aucune notification" && heldText(["Mail"]) == "1 notification : Mail" && heldText(["A", "B", "A"]) == "3 notifications : A, B" && heldText(["A", "B", "C", "D"]) == "4 notifications : A, B, C…")
    check("un outil allume l'onglet des outils", Page.toolbox.allSatisfy { $0.tab == .tools } && Page.music.tab == .music && Page.claude.tab == .claude)
}

// Tailles
let m = Metrics(notch: 179, bar: 32)
check("au repos, exactement l'encoche", m.box(.idle, .init()).width == 179 && m.box(.idle, .init()).height == 32)
for face in Face.allCases { for page in Page.allCases { let box = m.box(face, .init(music: true, claudes: 9, page: page)); check("\(face.rawValue) contient l'encoche et tient dans sa fenêtre, ombre comprise", box.width >= 179 && box.height >= 32 && box.height <= Metrics.canvas.height - 40 && box.width <= Metrics.canvas.width - 76) } }
// Les onglets sont posés sur openWidth, au milieu : une page plus étroite les couperait, et un clic y laisserait la souris dehors.
check("les onglets tiennent dans toutes les pages", Page.allCases.allSatisfy { m.box(.open, .init(music: true, files: true, page: $0)).width >= Metrics.openWidth })

print(failures == 0 ? "\(count) vérifications réussies" : "\(failures) échecs sur \(count)")
exit(failures == 0 ? 0 : 1)
