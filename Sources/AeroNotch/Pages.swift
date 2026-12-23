import SwiftUI
import NotchCore

let timerOrange = Color(red: 1, green: 0.66, blue: 0.28)

/// Les onglets, à gauche de l'encoche.
struct Tabs: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var shelf: Shelf
    var body: some View {
        HStack(spacing: 3) {
            ForEach(Page.tabs, id: \.self) { page in
                let here = model.page.tab == page, busy = page == .tools ? model.activity?.page.tone : nil
                Button { model.show(page) } label: {
                    Image(systemName: page.symbol).font(.system(size: page == .tools ? 11 : 11.5, weight: .semibold)).foregroundStyle(busy ?? .white.opacity(here ? 1 : 0.5))
                        .frame(width: 30, height: 23)
                        .background { if here { Capsule().fill(.white.opacity(0.17)) } }
                        .overlay(alignment: .topTrailing) { if page == .files, !shelf.items.isEmpty, !here { Circle().fill(model.bright).frame(width: 5, height: 5).offset(x: -4, y: 3) } }
                        .contentShape(Capsule())
                }.buttonStyle(.plain).help(page.name).accessibilityLabel(page.name)
            }
        }
    }
}

// MARK: - Minuteur

struct TimerPage: View {
    @ObservedObject var model: IslandModel
    var body: some View {
        if let timer = model.countdown {
            TimelineView(.periodic(from: .now, by: timer.paused ? 60 : 0.25)) { time in
                let now = time.date.timeIntervalSince1970
                HStack(spacing: 16) {
                    Ring(part: timer.fraction(at: now), width: 5).frame(width: 46, height: 46)
                        .overlay { Image(systemName: timer.paused ? "pause.fill" : "timer").font(.system(size: 16, weight: .semibold)).foregroundStyle(timerOrange) }
                    Text(timer.text(at: now)).font(.system(size: 38, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(.white)
                        .contentTransition(.numericText(countsDown: true)).animation(.easeOut(duration: 0.2), value: timer.text(at: now)).fixedSize()
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        Pill("+5") { model.extendTimer(5) }
                        Tap(timer.paused ? "play.fill" : "pause.fill", size: 14, side: 36, veil: true, label: timer.paused ? "Reprendre" : "Pause", action: model.toggleTimer)
                        Tap("xmark", size: 13, side: 36, veil: true, label: "Arrêter", action: model.stopTimer)
                    }
                }.padding(.horizontal, 22).frame(maxHeight: .infinity)
            }
        } else {
            Dial(from: model.lastMinutes, start: model.startTimer).transition(.blurReplace)
        }
    }
}

struct Ring: View {
    let part: Double
    let width: CGFloat
    var color = timerOrange
    var body: some View {
        Circle().stroke(.white.opacity(0.2), lineWidth: width).overlay {
            Circle().trim(from: 0, to: part).stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90)).animation(.linear(duration: 0.25), value: part)
        }.padding(width / 2)
    }
}

/// Un bouton posé sur un voile clair.
struct Veiled<S: Shape>: ButtonStyle {
    let shape: S
    var strong = false
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, shape: shape, strong: strong) }
    private struct Face: View {
        let configuration: Configuration
        let shape: S
        let strong: Bool
        @State private var over = false
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label.background(shape.fill(.white.opacity(over ? 0.27 : strong ? 0.22 : 0.13))).contentShape(shape)
                .scaleEffect(configuration.isPressed ? 0.92 : 1).opacity(enabled ? 1 : 0.4).onHover { over = $0 }
                .animation(.easeOut(duration: 0.14), value: over).animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
        }
    }
}
struct Pill: View {
    let text: String
    var symbol: String?
    var strong = false
    let action: () -> Void
    init(_ text: String, symbol: String? = nil, strong: Bool = false, action: @escaping () -> Void) { self.text = text; self.symbol = symbol; self.strong = strong; self.action = action }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
                Text(text).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
            }.foregroundStyle(.white).padding(.horizontal, 12).frame(height: 30)
        }.buttonStyle(Veiled(shape: Capsule(), strong: strong))
    }
}

// MARK: - Fichiers

struct FilesPage: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var shelf: Shelf

    var body: some View {
        if shelf.items.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down").font(.system(size: 21, weight: .medium)).foregroundStyle(.white.opacity(0.85))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Glisse un fichier sur l’encoche").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(.white)
                    Text("Pour le garder, le convertir ou l’envoyer").font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) { ForEach(shelf.items) { Tile(item: $0, shelf: shelf, color: model.bright) } }.padding(.horizontal, 16)
                }.scrollIndicators(.never).frame(height: 82)
                Spacer(minLength: 4)
                Group {
                    if let progress = shelf.progress { working(progress) } else if shelf.choosing { formats } else { actions }
                }.frame(height: 30)
                Text(shelf.status.isEmpty ? count : shelf.status).font(.system(size: 11, weight: .medium)).foregroundStyle(shelf.failed ? Color.orange : .white.opacity(0.68))
                    .lineLimit(1).truncationMode(.middle).padding(.horizontal, 22).padding(.top, 7)
            }.padding(.top, 4).padding(.bottom, 11)
        }
    }
    private var count: String {
        let n = shelf.selected.isEmpty ? shelf.items.count : shelf.selected.count
        return shelf.selected.isEmpty ? (n == 1 ? "1 fichier" : "\(n) fichiers, clique pour en choisir") : (n == 1 ? "1 fichier choisi" : "\(n) fichiers choisis")
    }
    private var actions: some View {
        HStack(spacing: 8) {
            Pill("Convertir", symbol: "arrow.triangle.2.circlepath", strong: true) { withAnimation(.spring(duration: 0.3)) { shelf.choosing = true } }.disabled(shelf.formats.isEmpty)
            Pill("AirDrop", symbol: "dot.radiowaves.left.and.right") { shelf.airdrop(shelf.targets.map(\.url)) }
            Pill("Finder", symbol: "folder") { shelf.reveal() }
            Pill("Retirer", symbol: "xmark") { shelf.remove(shelf.targets) }
        }
    }
    private var formats: some View {
        HStack(spacing: 8) {
            Tap("chevron.left", size: 12, side: 30, veil: true, label: "Retour") { withAnimation(.spring(duration: 0.3)) { shelf.choosing = false } }.padding(.leading, 18)
            ScrollView(.horizontal) {
                HStack(spacing: 6) { ForEach(shelf.formats, id: \.self) { format in Pill(format.label, symbol: format.symbol) { shelf.convert(format) } } }.padding(.trailing, 18)
            }.scrollIndicators(.never)
        }
    }
    private func working(_ progress: Double) -> some View {
        HStack(spacing: 12) {
            GeometryReader { room in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.2))
                    Capsule().fill(model.bright).frame(width: max(6, room.size.width * progress)).animation(.easeOut(duration: 0.3), value: progress)
                }.frame(height: 6).frame(maxHeight: .infinity)
            }
            Tap("xmark", size: 11, side: 26, veil: true, label: "Arrêter", action: shelf.cancel)
        }.padding(.horizontal, 24)
    }

    private struct Tile: View {
        let item: Shelf.Item
        @ObservedObject var shelf: Shelf
        let color: Color
        @State private var over = false
        var body: some View {
            let chosen = shelf.selected.contains(item.id)
            VStack(spacing: 4) {
                Image(nsImage: item.picture).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous)).frame(width: 50, height: 50).shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                Text(item.url.lastPathComponent).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.9)).lineLimit(1).truncationMode(.middle).frame(width: 66)
            }
            .padding(.vertical, 5).padding(.horizontal, 3)
            .background { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.white.opacity(chosen ? 0.2 : over ? 0.09 : 0)) }
            .overlay { if chosen { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(color.opacity(0.9), lineWidth: 1.5) } }
            .overlay { Handle(item: item, shelf: shelf) }
            .onHover { over = $0 }.help(item.url.path)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}

struct DropView: View {
    let side: Landing.Side?
    let color: Color
    var body: some View {
        HStack(spacing: 10) {
            place("Garder ici", "tray.and.arrow.down.fill", on: side != .airdrop)
            place("AirDrop", "dot.radiowaves.left.and.right", on: side == .airdrop).frame(width: 122)
        }
        .animation(.spring(duration: 0.3, bounce: 0.3), value: side)
    }
    private func place(_ text: String, _ symbol: String, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 22, weight: .semibold)).symbolEffect(.bounce, value: on)
            Text(text).font(.system(size: 12.5, weight: .semibold))
        }
        .foregroundStyle(.white.opacity(on ? 1 : 0.7)).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(.white.opacity(on ? 0.2 : 0.08)))
        .overlay(shape.strokeBorder(on ? color.opacity(0.95) : .white.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: on ? [] : [5, 4])))
    }
}

// MARK: - Notification

struct MessageView: View {
    let message: Message
    let icon: NSImage?
    var body: some View {
        HStack(alignment: .center, spacing: 13) {
            Group {
                if let icon { Image(nsImage: icon).resizable().scaledToFit() }
                else if let letter = message.from.first {
                    let h = hue(of: message.from)
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(LinearGradient(colors: [Color(RGB(h: h, s: 0.50, b: 0.92)), Color(RGB(h: h, s: 0.68, b: 0.66))], startPoint: .top, endPoint: .bottom))
                        .overlay { Text(String(letter).uppercased()).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(.white) }.padding(4)
                }
                else { Image(systemName: "bell.badge.fill").font(.system(size: 24)).foregroundStyle(.white) }
            }.frame(width: 46, height: 46)
            .overlay(alignment: .bottomTrailing) {
                if message.phone { Image(systemName: "iphone").font(.system(size: 10, weight: .bold)).foregroundStyle(.white).frame(width: 19, height: 19).background(Circle().fill(Color(white: 0.16))).overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.6)).offset(x: 3, y: 2).accessibilityLabel("De l’iPhone") }
            }
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 6) {
                    Text(message.title.isEmpty ? message.from : message.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Spacer(minLength: 0)
                    if !message.title.isEmpty { Text(message.from).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.6)).lineLimit(1).layoutPriority(-1) }
                }
                Text(message.text)
                    .font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white.opacity(0.82)).lineLimit(2)
            }
        }
        .shadow(color: .black.opacity(0.3), radius: 3, y: 1).padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
    }
}
