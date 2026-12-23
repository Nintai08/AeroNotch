import Foundation

public struct RGB: Equatable, Sendable {
    public var r, g, b: Double
    public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }

    public var hsb: (h: Double, s: Double, b: Double) {
        let hi = max(r, g, b), lo = min(r, g, b), d = hi - lo
        guard d > 0.0001 else { return (0, 0, hi) }
        var h = hi == r ? (g - b) / d : hi == g ? 2 + (b - r) / d : 4 + (r - g) / d
        h /= 6
        return (h < 0 ? h + 1 : h, d / hi, hi)
    }
    public init(h: Double, s: Double, b v: Double) {
        let i = (h * 6).rounded(.down), f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        switch Int(i) % 6 {
        case 0: self.init(v, t, p)
        case 1: self.init(q, v, p)
        case 2: self.init(p, v, t)
        case 3: self.init(p, q, v)
        case 4: self.init(t, p, v)
        default: self.init(v, p, q)
        }
    }
}

public enum Palette {
    /// La couleur la plus présente ET vive d'une pochette (pixels RVBA). nil si elle est grise.
    public static func dominant(_ pixels: [UInt8]) -> RGB? {
        var weight = [Double](repeating: 0, count: 24), sum = [(Double, Double, Double)](repeating: (0, 0, 0), count: 24)
        for i in stride(from: 0, to: pixels.count - 3, by: 4) {
            let c = RGB(Double(pixels[i]) / 255, Double(pixels[i + 1]) / 255, Double(pixels[i + 2]) / 255), v = c.hsb
            guard v.s > 0.18, v.b > 0.15 else { continue }
            let w = v.s * v.s * v.b, k = min(23, Int(v.h * 24))
            weight[k] += w; sum[k].0 += c.r * w; sum[k].1 += c.g * w; sum[k].2 += c.b * w
        }
        guard let best = weight.indices.max(by: { weight[$0] < weight[$1] }), weight[best] > Double(pixels.count / 4) * 0.01 else { return nil }
        return RGB(sum[best].0 / weight[best], sum[best].1 / weight[best], sum[best].2 / weight[best])
    }
    /// Pour les barres du son : toujours clair, pour se lire sur le verre sombre.
    public static func bright(_ c: RGB) -> RGB { let v = c.hsb; return RGB(h: v.h, s: min(v.s, 0.62), b: max(v.b, 0.95)) }
    /// Pour teinter le verre : toujours sombre, pour que le texte blanc se lise.
    public static func deep(_ c: RGB) -> RGB { let v = c.hsb; return RGB(h: v.h, s: min(1, v.s * 1.1), b: min(v.b, 0.34)) }
}
