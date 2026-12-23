import SwiftUI
import NotchCore

/// La règle du minuteur, comme sur l'iPhone : elle glisse sous une flèche fixe.
struct Dial: View {
    let start: (Double) -> Void
    @State private var minutes: Double
    init(from minutes: Double, start: @escaping (Double) -> Void) { self.start = start; _minutes = State(initialValue: minutes) }
    @State private var from: Double?
    @State private var monitor: Any?
    @State private var settle: DispatchWorkItem?
    @Environment(\.accessibilityReduceMotion) private var still
    private static let limit = 1.0...180.0, gap: CGFloat = 10.5

    private var chosen: Double { min(Self.limit.upperBound, max(Self.limit.lowerBound, minutes.rounded())) }

    var body: some View {
        VStack(spacing: 4) {
            VStack(spacing: 3) {
                Ruler(value: minutes, gap: Self.gap, last: Int(Self.limit.upperBound)).frame(height: 50)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12), .init(color: .black, location: 0.84), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
                Image(systemName: "triangle.fill").font(.system(size: 9)).foregroundStyle(timerOrange)
            }
            .contentShape(Rectangle()).gesture(drag)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button { start(chosen) } label: { Text("Démarrer").font(.system(size: 14, weight: .semibold)).foregroundStyle(timerOrange).padding(.horizontal, 18).frame(height: 36) }
                    .buttonStyle(Tinted())
                Spacer(minLength: 0)
                Text(clock(chosen * 60)).font(.system(size: 36, weight: .light, design: .rounded).monospacedDigit()).foregroundStyle(timerOrange)
                    .contentTransition(.numericText(value: chosen)).animation(still ? nil : .snappy(duration: 0.18), value: chosen).fixedSize()
            }.padding(.horizontal, 20)
        }
        .padding(.top, 6).padding(.bottom, 14)
        .onChange(of: chosen) { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
        .onAppear { monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in scroll(event); return nil } }
        .onDisappear { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil; settle?.cancel() }
        .accessibilityElement(children: .contain)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { move in
                if from == nil { from = minutes }
                minutes = held((from ?? minutes) - Double(move.translation.width / Self.gap))
            }
            .onEnded { move in
                let begin = from ?? minutes
                from = nil
                // Sans bouger, c'est un clic sur une graduation. Sinon la règle continue sur sa lancée.
                rest(on: abs(move.translation.width) < 3 ? nil : begin - Double(move.predictedEndTranslation.width / Self.gap))
            }
    }
    /// Deux doigts sur le pavé tactile, ou la molette.
    private func scroll(_ event: NSEvent) {
        let raw = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
        minutes = held(minutes - Double(event.hasPreciseScrollingDeltas ? raw / Self.gap : raw))
        settle?.cancel()
        let work = DispatchWorkItem { rest(on: nil) }
        settle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: work)
    }
    /// Au bout de la règle, elle résiste au lieu de s'arrêter net.
    private func held(_ value: Double) -> Double {
        let low = Self.limit.lowerBound, high = Self.limit.upperBound
        return value < low ? low - min(2.5, (low - value) * 0.3) : value > high ? high + min(2.5, (value - high) * 0.3) : value
    }
    private func rest(on target: Double?) {
        let end = min(Self.limit.upperBound, max(Self.limit.lowerBound, (target ?? minutes).rounded()))
        withAnimation(still ? nil : .spring(duration: target == nil ? 0.22 : 0.55, bounce: 0.1)) { minutes = end }
    }

    private struct Tinted: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.background(Capsule().fill(timerOrange.opacity(configuration.isPressed ? 0.4 : 0.24))).contentShape(Capsule())
                .scaleEffect(configuration.isPressed ? 0.94 : 1).animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
        }
    }
}

/// Les graduations : pleines jusqu'à la flèche, pâles après.
private struct Ruler: View, Animatable {
    var value: Double
    let gap: CGFloat
    let last: Int
    var animatableData: Double { get { value } set { value = newValue } }

    var body: some View {
        Canvas { context, size in
            let middle = size.width / 2, reach = Double(middle / gap) + 1
            for i in max(0, Int(value - reach))...min(last, max(0, Int(value + reach) + 1)) {
                let x = middle + CGFloat(Double(i) - value) * gap, major = i % 5 == 0, on = Double(i) <= value + 0.01
                let color = timerOrange.opacity(on ? 1 : 0.38), tall: CGFloat = major ? 27 : 22
                context.fill(Path(roundedRect: CGRect(x: x - 1.3, y: size.height - tall, width: 2.6, height: tall), cornerRadius: 1.3), with: .color(color))
                if major { context.draw(Text("\(i)").font(.system(size: 12.5, weight: .semibold, design: .rounded)).foregroundStyle(color), at: CGPoint(x: x, y: 9)) }
            }
        }.accessibilityHidden(true)
    }
}
