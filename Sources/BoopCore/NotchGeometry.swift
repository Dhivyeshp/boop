#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Where the notch is and how big the black shape should be.
/// Coordinates are AppKit's: the origin is at the bottom left.
public struct NotchGeometry: Equatable, Sendable {
    /// The window is always this big: the notch at its largest, with room for the flares and the bounce.
    public static let windowSize = CGSize(width: 660, height: 410)

    public enum Size: String, CaseIterable, Sendable {
        case compact, regular, large

        var width: CGFloat { self == .compact ? 512 : self == .regular ? 544 : 620 }
        var height: CGFloat { self == .large ? 182 : 158 }
    }

    /// - Parameter hasEvent: whether there is a line for the next event at the bottom
    public static func openSize(_ size: Size = .regular, hasEvent: Bool = false) -> CGSize {
        CGSize(width: size.width, height: size.height + (hasEvent ? 30 : 0))
    }

    /// The open notch with the mirror on, tall enough for the camera's whole picture.
    /// - Parameter margin: what is left free at either side
    public static func mirrorSize(_ size: Size = .regular, top: CGFloat, margin: CGFloat) -> CGSize {
        CGSize(width: size.width, height: ((size.width - margin * 2) * 9 / 16).rounded() + top + 8 + 16)
    }

    public let screen: CGRect
    public let notch: CGSize
    public let hasNotch: Bool
    /// The idle face sits in the middle instead of beside the camera. Below it on a real notch, as nothing shows where the camera is.
    public var centersFace = false
    static let chin: CGFloat = 20

    /// Whether the closed shape is the face alone, in the middle.
    public func isFaceCentered(for activity: Activity) -> Bool { centersFace && activity == .face }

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
        if isFaceCentered(for: activity) { return CGSize(width: notch.width, height: notch.height + (hasNotch ? Self.chin : 0)) }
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

    /// Whether the pointer is on the face below the camera, where a window's tabs may be.
    public func isOverChin(_ point: CGPoint, activity: Activity) -> Bool {
        hasNotch && isFaceCentered(for: activity) && point.y < screen.maxY - notch.height && isOverClosed(point, activity: activity)
    }

    /// Whether the pointer is on the open notch, or close enough not to have left on purpose.
    public func isOverOpen(_ point: CGPoint, size: CGSize) -> Bool {
        Self.contains(frame(for: size).insetBy(dx: -26, dy: -30), point)
    }

    /// Like `CGRect.contains`, but the far edges count: a pointer pushed
    /// against the top of the screen reports y == maxY.
    static func contains(_ rect: CGRect, _ p: CGPoint) -> Bool {
        p.x >= rect.minX && p.x <= rect.maxX && p.y >= rect.minY && p.y <= rect.maxY
    }
}
