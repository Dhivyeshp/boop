import BoopCore
import SwiftUI

extension Color {
    init(_ tint: Tint) { self.init(red: tint.red, green: tint.green, blue: tint.blue) }
}

extension NSImage {
    /// The average color, made vivid.
    var tint: Tint? {
        guard let image = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else { return nil }
        return Tint(red: Double(pixel[0]) / 255, green: Double(pixel[1]) / 255, blue: Double(pixel[2]) / 255).vivid
    }
}

/// A round button that lights up under the pointer and gives a little when pressed.
struct RoundButtonStyle: ButtonStyle {
    var size: CGFloat = 30
    var isProminent = false

    func makeBody(configuration: Configuration) -> some View {
        RoundButton(configuration: configuration, size: size, isProminent: isProminent)
    }

    private struct RoundButton: View {
        let configuration: Configuration
        let size: CGFloat
        let isProminent: Bool
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle(isProminent ? Color.black : Color.white)
                .frame(width: size, height: size)
                .background(Circle().fill(.white.opacity(isProminent ? (isHovered ? 1 : 0.92) : (isHovered ? 0.16 : 0))))
                .contentShape(Circle())
                .scaleEffect(configuration.isPressed ? 0.88 : 1)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
