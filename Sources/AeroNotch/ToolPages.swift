import SwiftUI
import NotchCore

/// La couleur de chaque outil : douce, et la même partout où il apparaît.
extension Page {
    var tone: Color {
        switch self {
        case .timer: timerOrange
        case .stopwatch: Color(red: 0.42, green: 0.90, blue: 0.80)
        case .batteries: Color(red: 0.50, green: 0.90, blue: 0.55)
        case .memory: Color(red: 0.48, green: 0.74, blue: 1)
        case .focus: Color(red: 0.76, green: 0.67, blue: 1)
        case .shortcuts: Color(red: 0.98, green: 0.56, blue: 0.80)
        default: .white
        }
    }
    /// Le fond du verre, dans la même teinte, très sombre.
    var glow: RGB? {
        switch self {
        case .timer: RGB(0.32, 0.17, 0.04)
        case .stopwatch: RGB(0.03, 0.23, 0.20)
        case .batteries: RGB(0.06, 0.23, 0.10)
        case .memory: RGB(0.05, 0.16, 0.33)
        case .focus: RGB(0.19, 0.13, 0.36)
        case .shortcuts: RGB(0.28, 0.10, 0.21)
        case .claude: RGB(0.33, 0.16, 0.11)
        default: nil
        }
    }
    var symbol: String {
        switch self {
        case .music: "play.circle.fill"
        case .files: "tray.full.fill"
        case .tools: "square.grid.2x2.fill"
        case .timer: "timer"
        case .stopwatch: "stopwatch.fill"
        case .batteries: "battery.75percent"
        case .memory: "memorychip.fill"
        case .focus: "moon.fill"
        case .shortcuts: "hand.tap.fill"
        case .claude: "sparkle"
        }
    }
    var name: String {
        switch self {
        case .music: "Lecture"
        case .files: "Fichiers"
        case .tools: "Outils"
        case .timer: "Minuteur"
        case .stopwatch: "Chrono"
        case .batteries: "Batteries"
        case .memory: "Mémoire"
        case .focus: "Concentration"
        case .shortcuts: "Raccourcis"
        case .claude: "Claude"
        }
    }
}

// MARK: - Le petit menu

struct ToolsPage: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var gauges: Gauges

    var body: some View {
        TimelineView(.periodic(from: .now, by: model.activity == nil ? 60 : 1)) { time in
            let now = time.date.timeIntervalSince1970
            HStack(spacing: 0) { ForEach(Page.toolbox, id: \.self) { page in Tile(page: page, state: state(page, now)) { model.show(page) }.frame(maxWidth: .infinity) } }
        }
        .padding(.horizontal, 7).padding(.top, 2).padding(.bottom, 12).frame(maxHeight: .infinity)
        .task { while !Task.isCancelled { gauges.glance(); try? await Task.sleep(for: .seconds(4)) } }
    }

    struct State_: Equatable { var ring: Double?; var text: String?; var alarm = false }
    /// Ce qui tourne se lit dès le menu, sans ouvrir l'outil.
    private func state(_ page: Page, _ now: Double) -> State_ {
        switch page {
        case .timer: return model.countdown.map { State_(ring: $0.fraction(at: now), text: $0.text(at: now)) } ?? State_()
        case .stopwatch: return model.stopwatch.map { State_(ring: $0.elapsed(at: now).truncatingRemainder(dividingBy: 60) / 60, text: clock($0.elapsed(at: now))) } ?? State_()
        case .batteries: return gauges.cells.min { $0.level < $1.level }.map { State_(ring: Double($0.level) / 100, alarm: $0.level <= 20 && !$0.charging) } ?? State_()
        case .memory: return gauges.memory.map { State_(ring: $0.part, alarm: $0.pressure >= 4) } ?? State_()
        case .focus: return model.focus.map { State_(ring: $0.fraction(at: now), text: $0.text(at: now)) } ?? State_()
        default: return State_()
        }
    }

    private struct Tile: View {
        let page: Page
        let state: State_
        let open: () -> Void
        @State private var over = false
        var body: some View {
            let color = state.alarm ? Color(red: 1, green: 0.45, blue: 0.38) : page.tone
            Button(action: open) {
                VStack(spacing: 6) {
                    ZStack {
                        Circle().fill(color.opacity(over ? 0.30 : 0.15))
                        if let ring = state.ring { Ring(part: ring, width: 2.6, color: color).padding(0.5) }
                        Image(systemName: page.symbol).font(.system(size: page == .batteries ? 14 : 16, weight: .semibold)).foregroundStyle(color)
                    }.frame(width: 42, height: 42)
                    Text(state.text ?? page.name).font(.system(size: 10, weight: state.text == nil ? .medium : .semibold).monospacedDigit()).foregroundStyle(state.text == nil ? .white.opacity(over ? 1 : 0.78) : color).lineLimit(1).fixedSize()
                }.frame(maxWidth: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(Squeeze()).onHover { over = $0 }.animation(.easeOut(duration: 0.14), value: over)
            .accessibilityLabel(page.name + (state.text.map { ", \($0)" } ?? ""))
        }
    }
}
struct Squeeze: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.scaleEffect(configuration.isPressed ? 0.9 : 1).animation(.spring(duration: 0.25, bounce: 0.45), value: configuration.isPressed) }
}

// MARK: - Chronomètre

struct StopwatchPage: View {
    @ObservedObject var model: IslandModel
    private let tone = Page.stopwatch.tone
    var body: some View {
        let watch = model.stopwatch, running = watch?.running == true
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                // Trente images par seconde, et seulement pendant qu'on le regarde tourner.
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { time in
                    let (main, small) = hundredths(watch?.elapsed(at: time.date.timeIntervalSince1970) ?? 0)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(main).font(.system(size: 40, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(.white)
                        Text(small).font(.system(size: 23, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(tone)
                    }.fixedSize()
                }
                Spacer(minLength: 0)
                if running { Pill("Tour", symbol: "flag.fill", action: model.lap).transition(.scale(scale: 0.7).combined(with: .opacity)) }
                else if watch != nil { Tap("arrow.counterclockwise", size: 14, side: 38, veil: true, label: "Remettre à zéro", action: model.resetStopwatch).transition(.scale(scale: 0.7).combined(with: .opacity)) }
                Tap(running ? "pause.fill" : "play.fill", size: 17, side: 44, tint: tone.opacity(0.42), label: running ? "Arrêter" : watch == nil ? "Démarrer" : "Reprendre", action: model.toggleStopwatch)
            }.padding(.leading, 24).padding(.trailing, 20).frame(maxHeight: .infinity)
            if let watch, !watch.marks.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(watch.laps, id: \.number) { lap in
                            let (main, small) = hundredths(lap.time)
                            HStack(spacing: 5) {
                                Text("\(lap.number)").foregroundStyle(tone)
                                Text(main + small).foregroundStyle(.white.opacity(0.9))
                            }.font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit()).padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(.white.opacity(0.1)))
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }.padding(.horizontal, 20)
                }.scrollIndicators(.never).frame(height: 24).padding(.bottom, 16)
            }
        }
        .animation(.spring(duration: 0.38, bounce: 0.2), value: running).animation(.spring(duration: 0.38, bounce: 0.2), value: watch?.marks.count)
    }
}

// MARK: - Batteries

struct BatteriesPage: View {
    @ObservedObject var gauges: Gauges
    var body: some View {
        Group {
            if gauges.cells.isEmpty { Text("Aucune batterie trouvée").font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7)) }
            else {
                ViewThatFits(in: .horizontal) {
                    row.frame(maxWidth: .infinity)
                    ScrollView(.horizontal) { row }.scrollIndicators(.never)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, 8)
        .task { while !Task.isCancelled { await gauges.readCells(); try? await Task.sleep(for: .seconds(8)) } }
    }
    private var row: some View { HStack(alignment: .top, spacing: 4) { ForEach(gauges.cells) { Gauge(cell: $0) } }.padding(.horizontal, 14) }

    private struct Gauge: View {
        let cell: Cell
        var body: some View {
            let color = cell.level <= 20 && !cell.charging ? Color(red: 1, green: 0.45, blue: 0.38) : Page.batteries.tone
            VStack(spacing: 5) {
                Ring(part: Double(cell.level) / 100, width: 4.5, color: color).frame(width: 52, height: 52)
                    .overlay { Image(systemName: cell.symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(.white.opacity(0.95)) }
                    .overlay(alignment: .top) {
                        if cell.charging { Image(systemName: "bolt.fill").font(.system(size: 11, weight: .black)).foregroundStyle(color).shadow(color: .black, radius: 2).shadow(color: .black, radius: 1).offset(y: -4) }
                    }
                VStack(spacing: 1) {
                    Text("\(cell.level) %").font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white)
                    Text(detail).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.white.opacity(0.68)).lineLimit(1).truncationMode(.tail)
                }
            }.frame(width: 88).help(cell.name).accessibilityElement(children: .ignore).accessibilityLabel("\(cell.name), \(cell.level) %\(cell.charging ? ", en charge" : "")")
        }
        /// Deux écouteurs qui ne se vident pas pareil : on le dit.
        private var detail: String {
            let ears = cell.parts.filter { $0.name == "G" || $0.name == "D" }
            return ears.count == 2 && abs(ears[0].level - ears[1].level) >= 5 ? ears.map { "\($0.name) \($0.level)" }.joined(separator: "  ") : cell.name
        }
    }
}

// MARK: - Mémoire

struct MemoryPage: View {
    @ObservedObject var gauges: Gauges
    var body: some View {
        let memory = gauges.memory, color = (memory?.pressure ?? 1) >= 4 ? Color(red: 1, green: 0.45, blue: 0.38) : (memory?.pressure ?? 1) >= 2 ? Color(red: 1, green: 0.80, blue: 0.40) : Page.memory.tone
        HStack(spacing: 20) {
            VStack(spacing: 6) {
                Ring(part: memory?.part ?? 0, width: 6, color: color).frame(width: 66, height: 66)
                    .overlay { Text("\(Int(((memory?.part ?? 0) * 100).rounded()))").font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white).contentTransition(.numericText()) }
                VStack(spacing: 1) {
                    Text(memory?.word ?? " ").font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
                    Text(memory.map { "\(memoryText($0.used)) sur \(Int((Double($0.total) / 1_073_741_824).rounded()))" } ?? " ").font(.system(size: 10.5, weight: .medium)).foregroundStyle(.white.opacity(0.68))
                }.fixedSize()
            }.frame(width: 100)
            VStack(spacing: 9) {
                ForEach(gauges.heavy, id: \.name) { load in
                    HStack(spacing: 9) {
                        icon(load).frame(width: 22, height: 22)
                        VStack(spacing: 4) {
                            HStack(spacing: 6) {
                                Text(load.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                                Spacer(minLength: 0)
                                Text(memoryText(load.memory)).font(.system(size: 11.5, weight: .medium).monospacedDigit()).foregroundStyle(.white.opacity(0.75)).fixedSize()
                            }
                            GeometryReader { space in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.white.opacity(0.13))
                                    Capsule().fill(color.opacity(0.9)).frame(width: max(4, space.size.width * min(1, Double(load.memory) / Double(max(1, memory?.total ?? 1)))))
                                }
                            }.frame(height: 4)
                        }
                    }.transition(.opacity)
                }
            }.frame(maxWidth: .infinity)
        }
        .padding(.leading, 20).padding(.trailing, 24).padding(.bottom, 10).frame(maxHeight: .infinity)
        .animation(.spring(duration: 0.45, bounce: 0.1), value: memory).animation(.easeOut(duration: 0.25), value: gauges.heavy.map(\.name))
        .task { while !Task.isCancelled { await gauges.readMemory(); try? await Task.sleep(for: .seconds(4)) } }
    }
    @ViewBuilder private func icon(_ load: Load) -> some View {
        if let path = load.path { Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().scaledToFit() }
        else { Image(systemName: "sparkle").font(.system(size: 14, weight: .bold)).foregroundStyle(claudeCoral) }
    }
}

// MARK: - Concentration

struct FocusPage: View {
    @ObservedObject var model: IslandModel
    var body: some View {
        if let focus = model.focus {
            TimelineView(.periodic(from: .now, by: 0.25)) { time in
                let now = time.date.timeIntervalSince1970
                HStack(spacing: 16) {
                    Ring(part: focus.fraction(at: now), width: 5, color: Page.focus.tone).frame(width: 50, height: 50)
                        .overlay { Image(systemName: "moon.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Page.focus.tone) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(focus.text(at: now)).font(.system(size: 33, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(.white)
                            .contentTransition(.numericText(countsDown: true)).animation(.easeOut(duration: 0.2), value: focus.text(at: now)).fixedSize()
                        Text(model.held.isEmpty ? "Rien ne te dérange" : model.held.count == 1 ? "1 notification en attente" : "\(model.held.count) notifications en attente")
                            .font(.system(size: 11.5, weight: .medium)).foregroundStyle(.white.opacity(0.7)).lineLimit(1).fixedSize().contentTransition(.numericText())
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        Pill("+5") { model.extendFocus(5) }
                        Tap("xmark", size: 13, side: 36, veil: true, label: "Arrêter", action: model.stopFocus)
                    }
                }.padding(.horizontal, 22).frame(maxHeight: .infinity)
            }
        } else {
            Dial(from: model.lastFocus, color: Page.focus.tone, note: model.canFocus ? "Les notifications\nattendent la fin" : "Demande l’autorisation\nAccessibilité", start: model.startFocus).transition(.blurReplace)
        }
    }
}
