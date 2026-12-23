import Foundation

/// Ce qui arrive en rafale passe chacun à son tour, au lieu de s'écraser.
public struct Turns<Item> {
    /// Le temps laissé à chacun quand un autre attend, et au-delà duquel ce n'est plus la peine de le montrer.
    public static var reading: Double { 2.8 }
    public static var patience: Double { 45 }
    private var waiting: [(item: Item, at: Double)] = [], since = -Double.infinity
    public init() {}
    public var isEmpty: Bool { waiting.isEmpty }
    public mutating func add(_ item: Item, now: Double) {
        waiting.append((item, now))
        if waiting.count > 8 { waiting.removeFirst() }
    }
    public mutating func clear() { waiting = [] }
    /// Celui à montrer maintenant ; nil si le précédent n'a pas eu son temps, ou si la place n'est pas libre.
    public mutating func next(now: Double, free: Bool) -> Item? {
        waiting.removeAll { now - $0.at > Self.patience }
        guard free, !waiting.isEmpty, now - since >= Self.reading else { return nil }
        since = now
        return waiting.removeFirst().item
    }
}
