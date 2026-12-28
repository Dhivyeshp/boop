import BoopCore
import SwiftUI

private struct AccentKey: EnvironmentKey { static let defaultValue = Color.orange }

extension EnvironmentValues {
    /// The color of timers, dates and ticks.
    var accent: Color {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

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
                .background {
                    if isProminent {
                        Circle().fill(.white.opacity(isHovered ? 1 : 0.92))
                    } else {
                        GlassPane(shape: Circle(), strength: isHovered ? 1.3 : 0.6)
                    }
                }
                .contentShape(Circle())
                .scaleEffect(configuration.isPressed ? 0.88 : 1)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

extension View {
    /// Digits roll to their new value instead of jumping.
    func rolling(_ value: Double) -> some View { modifier(Rolling(value: value)) }
}

private struct Rolling: ViewModifier {
    let value: Double
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        if isStill {
            content
        } else {
            content.contentTransition(.numericText()).animation(.spring(response: 0.3, dampingFraction: 0.85), value: value)
        }
    }
}

// MARK: Glass

/// Blurs whatever is behind the window.
struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active // the panel is never the active window
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// A pane of glass: lit from the top left, with a bright edge there and a faint one opposite.
struct GlassPane<S: InsettableShape>: View {
    let shape: S
    var tint = Color.white
    var strength = 1.0

    var body: some View {
        shape.fill(LinearGradient(colors: [tint.opacity(0.22 * strength), tint.opacity(0.07 * strength)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.strokeBorder(LinearGradient(
                stops: [.init(color: .white.opacity(0.5 * strength), location: 0), .init(color: .white.opacity(0.08), location: 0.45),
                        .init(color: .white.opacity(0.2 * strength), location: 1)],
                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
    }
}
