import XCTest
@testable import BoopCore

final class OutfitTests: XCTestCase {
    func testFurTakesTheColorChosen() {
        let green = Tint(red: 0.2, green: 0.8, blue: 0.4), tone = Outfit(fur: green).tone(Outfit.base)
        XCTAssertEqual(tone.x, 0.2, accuracy: 1e-9)
        XCTAssertEqual(tone.y, 0.8, accuracy: 1e-9)
        XCTAssertEqual(tone.z, 0.4, accuracy: 1e-9)
        XCTAssertEqual(Outfit(coat: .sky).tone(Outfit.base), Coat.sky.tone(Outfit.base))
    }

    func testEvenBlackAndWhiteFurStaysInRange() {
        for fur in [Tint(red: 0, green: 0, blue: 0), Tint(red: 1, green: 1, blue: 1)] {
            for color in [Outfit.base, SIMD3(0.95, 0.7, 0.86), SIMD3(0.8, 0.42, 0.53)] {
                let tone = Outfit(fur: fur).tone(color)
                XCTAssertTrue(tone.min() > 0.02 && tone.max() <= 1, "\(tone)")
            }
        }
    }

    func testHex() {
        XCTAssertEqual(Tint(hex: "#FF8800")?.hex, "#FF8800")
        XCTAssertEqual(Tint(hex: "0a1B2c")?.hex, "#0A1B2C")
        for wrong in ["", "#FFF", "#GG0000", "#FF88001", "+F8800", "#-F8800"] { XCTAssertNil(Tint(hex: wrong), wrong) }
    }

    func testTextStaysReadable() {
        for hex in ["#FFFFFF", "#FFFF00", "#00FF00", "#FF0000", "#0000FF", "#000000"] {
            let tint = Tint(hex: hex)!
            XCTAssertGreaterThanOrEqual(1.05 / (tint.behindText.luminance + 0.05), 4.5, hex) // white text on it
            XCTAssertGreaterThanOrEqual((tint.onBlack.luminance + 0.05) / 0.05, 4.5, hex) // it on black
        }
        let navy = Tint(hex: "#101840")!
        XCTAssertEqual(navy.behindText, navy)
    }

    func testRandomOnesDiffer() {
        var generator = SystemRandomNumberGenerator()
        XCTAssertNotEqual(Outfit.random(from: [.none, .bow], using: &generator), Outfit.random(from: [.none, .bow], using: &generator))
        for _ in 0..<50 { XCTAssertTrue([.none, .bow].contains(Outfit.random(from: [.none, .bow], using: &generator).extra)) }
    }

    func testHues() {
        XCTAssertEqual(Tint(hue: 0, saturation: 1, brightness: 1).hex, "#FF0000")
        XCTAssertEqual(Tint(hue: 1.0 / 3, saturation: 1, brightness: 1).hex, "#00FF00")
        XCTAssertEqual(Tint(hue: 2.0 / 3, saturation: 0.5, brightness: 1).hex, "#8080FF")
    }
}
