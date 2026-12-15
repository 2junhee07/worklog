import Foundation
import CoreGraphics

public enum EdgeSide: Sendable, Equatable { case left, right }

public func edgeSide(at point: CGPoint, screens: [CGRect]) -> EdgeSide? {
    for s in screens {
        guard point.y >= s.minY + s.height * 0.1, point.y <= s.maxY - s.height * 0.1 else { continue }
        let side: EdgeSide
        let outside: CGPoint
        if point.x >= s.minX, point.x <= s.minX + 1 {
            side = .left; outside = CGPoint(x: point.x - 2, y: point.y)
        } else if point.x <= s.maxX, point.x >= s.maxX - 1 {
            side = .right; outside = CGPoint(x: point.x + 2, y: point.y)
        } else { continue }
        if !screens.contains(where: { $0 != s && $0.contains(outside) }) { return side }
    }
    return nil
}

public struct EdgeTrigger: Sendable {
    public var dwell: TimeInterval = 0.3
    private var side: EdgeSide?
    private var since: TimeInterval = 0
    private var fired = false

    public init() {}

    public mutating func update(point: CGPoint, screens: [CGRect], buttonsDown: Bool, now: TimeInterval) -> EdgeSide? {
        guard !buttonsDown, let current = edgeSide(at: point, screens: screens) else {
            side = nil; fired = false
            return nil
        }
        if current != side { side = current; since = now; fired = false }
        if !fired, now - since >= dwell { fired = true; return current }
        return nil
    }
}

public struct AutoHide: Sendable {
    public var delay: TimeInterval = 0.5
    private var outsideSince: TimeInterval?

    public init() {}

    public mutating func reset() { outsideSince = nil }

    public mutating func update(mouseInside: Bool, isTyping: Bool, now: TimeInterval) -> Bool {
        if mouseInside || isTyping { outsideSince = nil; return false }
        let start = outsideSince ?? now
        outsideSince = start
        return now - start >= delay
    }
}
