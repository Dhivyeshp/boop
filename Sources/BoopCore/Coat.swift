import Foundation

/// The color of Boop's fur.
public enum Coat: String, CaseIterable, Sendable {
    case pink, lilac, sky, mint, honey, cocoa

    /// Everything on Boop is painted for pink fur; the other coats are that, turned around the color wheel.
    private var turn: (hue: Double, saturation: Double, value: Double) {
        switch self {
        case .pink: return (0, 1, 1)
        case .lilac: return (-0.2, 1, 1)
        case .sky: return (-0.38, 1.1, 1)
        case .mint: return (-0.5, 0.95, 0.96)
        case .honey: return (0.16, 1.6, 1)
        case .cocoa: return (0.09, 1.7, 0.72)
        }
    }

    public func tone(_ color: SIMD3<Double>) -> SIMD3<Double> {
        guard self != .pink else { return color }
        let high = color.max(), low = color.min(), range = high - low
        var hue = 0.0
        if range > 0 {
            if high == color.x { hue = (color.y - color.z) / range } else if high == color.y { hue = 2 + (color.z - color.x) / range } else { hue = 4 + (color.x - color.y) / range }
        }
        hue = hue / 6 + turn.hue
        hue -= hue.rounded(.down)
        let saturation = min(high > 0 ? range / high * turn.saturation : 0, 1), value = high * turn.value
        func channel(_ offset: Double) -> Double {
            let place = (offset + hue * 6).truncatingRemainder(dividingBy: 6)
            return value * (1 - saturation * max(0, min(place, 4 - place, 1)))
        }
        return SIMD3(channel(5), channel(3), channel(1))
    }
}
