import CoreGraphics
import Foundation

/// Où ranger une fenêtre. Les rectangles partent du haut de l'écran.
public enum Tile: String, Sendable, CaseIterable {
    case left, right, top, bottom, full, center
    public func frame(of window: CGRect, in area: CGRect) -> CGRect {
        let w = (area.width / 2).rounded(), h = (area.height / 2).rounded()
        switch self {
        case .left: return CGRect(x: area.minX, y: area.minY, width: w, height: area.height)
        case .right: return CGRect(x: area.minX + w, y: area.minY, width: area.width - w, height: area.height)
        case .top: return CGRect(x: area.minX, y: area.minY, width: area.width, height: h)
        case .bottom: return CGRect(x: area.minX, y: area.minY + h, width: area.width, height: area.height - h)
        case .full: return area
        case .center:
            let size = CGSize(width: min(window.width, area.width), height: min(window.height, area.height))
            return CGRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(), width: size.width, height: size.height)
        }
    }
}
