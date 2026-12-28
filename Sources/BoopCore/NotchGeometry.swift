#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Where the notch is and how big the black shape should be.
/// Coordinates are AppKit's: the origin is at the bottom left.
public struct NotchGeometry: Equatable, Sendable {
    public static let expandedSize = CGSize(width: 480, height: 200)

    public let screen: CGRect
    public let notch: CGSize
    public let hasNotch: Bool

    /// - Parameters:
    ///   - leftWidth: width of the menu bar area left of the notch, nil without a notch
    ///   - rightWidth: the same on the right
    public init(screen: CGRect, topInset: CGFloat, leftWidth: CGFloat?, rightWidth: CGFloat?) {
        self.screen = screen
        if topInset > 0, let leftWidth, let rightWidth, screen.width > leftWidth + rightWidth {
            hasNotch = true
            notch = CGSize(width: screen.width - leftWidth - rightWidth, height: topInset)
        } else {
            hasNotch = false
            notch = CGSize(width: 180, height: 28)
        }
    }

    /// Size of the closed shape. Without a notch there is nothing to hide, so it vanishes when idle.
    public func closedSize(for activity: Activity) -> CGSize {
        let wing = activity.wingWidth
        if wing == 0 && !hasNotch { return CGSize(width: notch.width, height: 0) }
        return CGSize(width: notch.width + wing * 2, height: notch.height)
    }

    /// A rect of the given size, hanging from the top center of the screen.
    public func frame(for size: CGSize) -> CGRect {
        CGRect(x: screen.midX - size.width / 2, y: screen.maxY - size.height,
               width: size.width, height: size.height)
    }

    /// Whether the pointer is on the closed notch. Without one, only a thin strip
    /// at the screen edge counts, so menu bar items stay easy to reach.
    /// `margin` makes the target bigger, for a file being dragged to it.
    public func isOverClosed(_ point: CGPoint, activity: Activity, margin: CGFloat = 0) -> Bool {
        var size = closedSize(for: activity)
        if size.height == 0 { size.height = 4 }
        return Self.contains(frame(for: size).insetBy(dx: -margin, dy: -margin), point)
    }

    public func isOverExpanded(_ point: CGPoint) -> Bool {
        Self.contains(frame(for: Self.expandedSize).insetBy(dx: -10, dy: -10), point)
    }

    /// Like `CGRect.contains`, but the far edges count: a pointer pushed
    /// against the top of the screen reports y == maxY.
    static func contains(_ rect: CGRect, _ p: CGPoint) -> Bool {
        p.x >= rect.minX && p.x <= rect.maxX && p.y >= rect.minY && p.y <= rect.maxY
    }
}
