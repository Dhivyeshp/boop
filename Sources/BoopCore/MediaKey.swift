import Foundation

/// The volume and brightness keys on the top row.
public enum MediaKey: Int, Sendable {
    case volumeUp = 0
    case volumeDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case mute = 7

    /// Unpacks the number macOS sends with a media key event:
    /// the key in the high half, 0xA (down) or 0xB (up) in the second byte.
    /// Nil for keys Boop leaves alone, such as play and pause.
    public static func decode(_ data1: Int) -> (key: MediaKey, isDown: Bool)? {
        guard let key = MediaKey(rawValue: (data1 >> 16) & 0xFFFF) else { return nil }
        switch (data1 >> 8) & 0xFF {
        case 0xA: return (key, true)
        case 0xB: return (key, false)
        default: return nil
        }
    }
}

public enum LevelStep {
    /// The next level on macOS's own scale: 16 steps, or 64 fine ones.
    public static func next(from level: Double, up: Bool, fine: Bool) -> Double {
        let steps = fine ? 64.0 : 16.0
        // Hardware rounds what it is given, so snap to the nearest step first.
        let target = (level * steps).rounded() + (up ? 1 : -1)
        return min(max(target / steps, 0), 1)
    }
}
