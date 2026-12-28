import Foundation

public enum HexColor {
    /// "#FF8800" from components that run from 0 to 1.
    public static func text(red: Double, green: Double, blue: Double) -> String {
        "#" + [red, green, blue].map { String(format: "%02X", Int((min(max($0, 0), 1) * 255).rounded())) }.joined()
    }
}
