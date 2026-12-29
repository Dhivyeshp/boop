import BoopCore
import SwiftUI

/// Boop's face, drawn from plain shapes so it is sharp at any size.
struct FaceView: View {
    @ObservedObject var face: FaceModel
    /// Height of the face; it is half again as wide.
    let size: CGFloat
    /// Instead of the usual white. A color chosen in the settings comes first.
    var tint: Color?
    /// False while out of sight, so nothing is animated for nobody.
    var isVisible = true
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        Group {
            if [.grooving, .tickled].contains(face.mood) && isVisible && !isStill {
                TimelineView(.animation(minimumInterval: 1 / Double(max(face.power.small, 1)), paused: face.power.small == 0)) { timeline in
                    let beat = timeline.date.timeIntervalSinceReferenceDate * .pi / (face.mood == .tickled ? 0.2 : 0.55)
                    features
                        .rotationEffect(.degrees(sin(beat / 2) * 9))
                        .offset(y: -abs(sin(beat)) * size * 0.12 + size * 0.05)
                }
            } else {
                features
            }
        }
        .frame(width: size * 1.5, height: size)
        .rotationEffect(.degrees(face.isTilted && !isStill ? 11 : 0))
        .offset(y: face.isHopping && !isStill ? -size * 0.2 : 0)
        .animation(isStill ? nil : .spring(response: 0.34, dampingFraction: 0.5), value: face.isTilted)
        .animation(isStill ? nil : .spring(response: 0.26, dampingFraction: 0.45), value: face.isHopping)
        .scaleEffect(x: isSquished ? 1.22 : 1, y: isSquished ? 0.68 : 1, anchor: .bottom)
        .animation(isStill ? nil : .spring(response: 0.28, dampingFraction: 0.42), value: isSquished)
        .animation(.easeInOut(duration: 0.2), value: face.mood)
        .accessibilityElement()
        .accessibilityLabel("Boop: \(face.mood.line)")
    }

    private var color: Color { face.color == .white ? tint ?? .white : Color(face.color.onBlack) }

    private var isSquished: Bool { face.mood == .booped && !isStill }

    private var features: some View {
        ZStack {
            eye(isLeft: true).offset(x: -size * 0.36)
            eye(isLeft: false).offset(x: size * 0.36)
            mouth.offset(y: size * 0.33).transition(.scale(scale: 0.3))
        }
        .offset(x: gaze.x * size * 0.2, y: -gaze.y * size * 0.12 - size * 0.05)
        .animation(isStill ? nil : .spring(response: 0.3, dampingFraction: 0.75), value: face.gaze)
    }

    /// Only an open eye looks around.
    private var gaze: CGPoint {
        [.awake, .happy, .tired, .excited].contains(face.mood) && !isStill ? face.gaze : .zero
    }

    private var line: StrokeStyle { StrokeStyle(lineWidth: max(size * 0.095, 1.5), lineCap: .round, lineJoin: .round) }

    @ViewBuilder private func eye(isLeft: Bool) -> some View {
        switch face.mood {
        case .awake, .tired:
            let open = face.mood == .tired ? 0.2 : 0.44
            let isShut = face.isBlinking || (face.isWinking && !isLeft)
            // Squeezed rather than resized: a new size is rounded to whole pixels, and this small that shows as steps.
            openEye.frame(width: size * eyeWidth, height: size * (face.style == .classic ? open : open * 0.95))
                .scaleEffect(x: isShut ? 1.12 : 1, y: isShut ? 0.07 / open : 1)
                .animation(isShut ? .easeOut(duration: 0.13) : .easeInOut(duration: 0.24), value: isShut)
        case .excited:
            Circle().fill(color).frame(width: size * 0.36)
                .overlay(alignment: .topLeading) { Circle().fill(.black).frame(width: size * 0.12).padding(size * 0.06) }
        case .happy, .proud, .grooving:
            Arc(bend: -1).stroke(color, style: line).frame(width: size * 0.3, height: size * 0.2)
        case .asleep, .yawning:
            Arc(bend: 1).stroke(color.opacity(0.75), style: line).frame(width: size * 0.3, height: size * 0.12)
        case .booped, .tickled:
            Squint().stroke(color, style: line).frame(width: size * 0.22, height: size * 0.3)
                .scaleEffect(x: isLeft ? 1 : -1)
        }
    }

    private var eyeWidth: Double { face.style == .classic ? 0.23 : face.style == .cat ? 0.3 : 0.4 }

    @ViewBuilder private var openEye: some View {
        switch face.style {
        case .classic: Capsule().fill(color)
        case .round: Ellipse().fill(color)
        case .cat: Ellipse().fill(color).overlay { Capsule().fill(.black).frame(width: size * 0.08).padding(.vertical, size * 0.05) }
        case .sparkly:
            Ellipse().fill(color).overlay(alignment: .topLeading) {
                Circle().fill(.black).frame(width: size * 0.13).padding(size * 0.07).opacity(face.isBlinking ? 0 : 1)
            }
        }
    }

    @ViewBuilder private var mouth: some View {
        switch face.mood {
        case .awake where face.style == .cat, .happy where face.style == .cat:
            HStack(spacing: 0) {
                ForEach(0..<2, id: \.self) { _ in Arc(bend: 1).stroke(color, style: line).frame(width: size * 0.17, height: size * 0.09) }
            }
        case .awake, .happy: Arc(bend: 1).stroke(color, style: line).frame(width: size * 0.26, height: size * 0.11)
        case .proud: Arc(bend: 1).stroke(color, style: line).frame(width: size * 0.42, height: size * 0.18)
        case .tired: Arc(bend: -1).stroke(color, style: line).frame(width: size * 0.24, height: size * 0.07)
        case .asleep: Circle().fill(color.opacity(0.75)).frame(width: size * 0.11)
        case .yawning: Ellipse().fill(color).frame(width: size * 0.24, height: size * 0.32)
        case .tickled, .excited: Ellipse().fill(color).frame(width: size * 0.3, height: size * 0.24)
        case .grooving: Ellipse().fill(color).frame(width: size * 0.2, height: size * 0.17)
        case .booped: Ellipse().fill(color).frame(width: size * 0.18, height: size * 0.22)
        }
    }
}

/// A shallow curve: a smile when `bend` is 1, a frown or a happy eye when it is -1.
private struct Arc: Shape {
    let bend: CGFloat

    func path(in rect: CGRect) -> Path {
        let ends = bend > 0 ? rect.minY : rect.maxY
        let middle = bend > 0 ? rect.maxY : rect.minY
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: ends))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: ends), control: CGPoint(x: rect.midX, y: middle * 2 - ends))
        return path
    }
}

/// An eye squeezed shut: >
private struct Squint: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

/// Boop up close, waiting to be booped.
struct BoopPage: View {
    @Environment(\.accent) private var accent
    @ObservedObject var face: FaceModel
    @ObservedObject var time: TimeModel
    let isVisible: Bool

    var body: some View {
        Button(action: face.boop) {
            HStack(spacing: 24) {
                CharacterView(face: face, isVisible: isVisible).frame(width: 170)
                VStack(alignment: .leading, spacing: 4) {
                    Text(face.mood.line).font(.system(size: 17, weight: .semibold))
                    Text(face.boops == 0 ? "Go on, give me a boop" : "\(face.boops) \(face.boops == 1 ? "boop" : "boops") so far")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).monospacedDigit()
                    // The gift needs the room.
                    if face.gift == .none { Text(time.log.summary(at: Date())).font(.system(size: 12, weight: .medium)).foregroundStyle(accent).monospacedDigit() }
                }
                .frame(width: 170, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(SquishStyle(face: face))
        .help("Boop")
        .overlay(alignment: .bottomTrailing) {
            if face.gift != .none {
                Button(action: face.tryOnGift) {
                    Label("Try on the \(face.gift.title.lowercased())", systemImage: "gift.fill").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.black).padding(.horizontal, 11).frame(height: 26).background(Capsule().fill(.white)).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 8)
            }
        }
        .padding(.vertical, -6)
    }
}

/// Two letters that drift while Boop sleeps.
struct SnoreView: View {
    /// It can go on for hours, so away from power the letters just change places now and then.
    let power: PowerBudget
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        TimelineView(.periodic(from: .now, by: 3)) { timeline in
            let isUp = !isStill && power.small > 0 && Int(timeline.date.timeIntervalSinceReferenceDate / 3) % 2 == 0
            HStack(alignment: .bottom, spacing: 1) {
                Text("z").font(.system(size: 8, weight: .bold, design: .rounded)).offset(y: isUp ? 0 : 2)
                Text("z").font(.system(size: 11, weight: .bold, design: .rounded)).offset(y: isUp ? -3 : 0)
            }
            .foregroundStyle(.white.opacity(0.6))
            .animation(power == .pluggedIn ? .easeInOut(duration: 0.8) : nil, value: isUp)
        }
        .accessibilityHidden(true)
    }
}
