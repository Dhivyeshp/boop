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

    public init(hue: Double, saturation: Double, brightness: Double) {
        func channel(_ offset: Double) -> Double {
            let place = (offset + hue * 6).truncatingRemainder(dividingBy: 6)
            return brightness * (1 - saturation * max(0, min(place, 4 - place, 1)))
        }
        self.init(red: channel(5), green: channel(3), blue: channel(1))
    }

    /// From "#FF8800", with or without the sign in front.
    public init?(hex: String) {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : Substring(hex)
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = Int(digits, radix: 16) else { return nil }
        self.init(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    public var hex: String { HexColor.text(red: red, green: green, blue: blue) }

    /// How bright it looks, from 0 to 1, the way contrast is measured.
    public var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// The same color, as dark as it takes to read white text on it.
    public var behindText: Tint {
        var share = 1.0
        while share > 0, Tint(red: red * share, green: green * share, blue: blue * share).luminance > 0.12 { share -= 0.02 }
        return Tint(red: red * share, green: green * share, blue: blue * share)
    }

    /// The same color, light enough to be seen on black.
    public var onBlack: Tint {
        var share = 0.0
        func mixed() -> Tint { Tint(red: red + (1 - red) * share, green: green + (1 - green) * share, blue: blue + (1 - blue) * share) }
        while share < 1, mixed().luminance < 0.18 { share += 0.02 }
        return mixed()
    }
}
