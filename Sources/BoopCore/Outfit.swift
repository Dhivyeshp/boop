import Foundation

/// Everything about how Boop looks that can be chosen.
public struct Outfit: Equatable, Sendable {
    public enum Ears: String, CaseIterable, Sendable { case none, bear, cat, bunny }
    public enum Extra: String, CaseIterable, Sendable { case none, bow, partyHat, crown, glasses, headphones, flower, beanie, halo, bowTie, wizardHat, topHat }

    public static let usualEyes = Tint(red: 0.05, green: 0.78, blue: 0.76)
    public static let usualExtra = Tint(red: 0.95, green: 0.3, blue: 0.36)

    public var coat: Coat
    /// Fur of any other color, instead of the coat.
    public var fur: Tint?
    public var eyes: Tint
    public var ears: Ears
    public var extra: Extra
    public var extraColor: Tint

    public init(coat: Coat = .pink, fur: Tint? = nil, eyes: Tint = usualEyes, ears: Ears = .none, extra: Extra = .none, extraColor: Tint = usualExtra) {
        (self.coat, self.fur, self.eyes, self.ears, self.extra, self.extraColor) = (coat, fur, eyes, ears, extra, extraColor)
    }

    /// What pink fur is painted with, and so what every other color is measured against.
    public static let base = SIMD3(1, 0.76, 0.83)

    /// A color painted for pink fur, turned to the one chosen.
    public func tone(_ color: SIMD3<Double>) -> SIMD3<Double> {
        guard let fur else { return coat.tone(color) }
        // Not quite black, or the fur would lose its shape.
        let wanted = SIMD3(max(fur.red, 0.07), max(fur.green, 0.07), max(fur.blue, 0.07))
        return (color / Self.base * wanted).clamped(lowerBound: SIMD3(repeating: 0), upperBound: SIMD3(repeating: 1))
    }

    /// Something else altogether, for those who like to be surprised.
    public static func random(from wardrobe: [Extra], using generator: inout some RandomNumberGenerator) -> Outfit {
        func color(_ saturation: ClosedRange<Double>, _ brightness: ClosedRange<Double>) -> Tint {
            Tint(hue: .random(in: 0..<1, using: &generator), saturation: .random(in: saturation, using: &generator), brightness: .random(in: brightness, using: &generator))
        }
        return Outfit(fur: color(0.12...0.55, 0.8...1), eyes: color(0.6...1, 0.55...0.9), ears: Ears.allCases.randomElement(using: &generator)!,
                      extra: wardrobe.randomElement(using: &generator) ?? .none, extraColor: color(0.55...0.85, 0.75...1))
    }
}
