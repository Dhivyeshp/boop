import Foundation

/// An accent color taken from the album art. Components run from 0 to 1.
public struct Tint: Equatable, Sendable {
    public var red, green, blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Averaging a picture gives a muddy color. This makes it bright enough to read
    /// on black and richer, while a gray cover stays gray.
    public var vivid: Tint {
        let high = max(red, green, blue), low = min(red, green, blue)
        guard high > 0 else { return Tint(red: 0.8, green: 0.8, blue: 0.8) }
        let saturation = (high - low) / high
        let brightness = max(high, 0.85)
        guard saturation > 0.08 else { return Tint(red: brightness, green: brightness, blue: brightness) }
        let boost = min(saturation * 1.5, 0.75) / saturation
        func adjust(_ value: Double) -> Double { brightness * (1 - (1 - value / high) * boost) }
        return Tint(red: adjust(red), green: adjust(green), blue: adjust(blue))
    }
}
