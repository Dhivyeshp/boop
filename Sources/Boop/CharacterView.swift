import BoopCore
import SceneKit
import SwiftUI

/// The 3D Boop, moved by the same moods and habits as the flat face. It only renders while someone can see it.
struct CharacterView: View {
    @ObservedObject var face: FaceModel
    var isVisible = true
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        Stage(isVisible: isVisible, isStill: isStill,
              pose: .init(mood: face.mood, gaze: isStill ? .zero : face.gaze, isBlinking: face.isBlinking,
                          isHopping: face.isHopping && !isStill, isTilted: face.isTilted && !isStill,
                          isPressed: face.isPressed && !isStill, boops: face.boops))
            .accessibilityElement()
            .accessibilityLabel("Boop: \(face.mood.line)")
    }

    private struct Stage: NSViewRepresentable {
        let isVisible: Bool
        let isStill: Bool
        let pose: CharacterPose

        @MainActor final class Coordinator {
            var character: CharacterScene?
            var pose: CharacterPose?
            var warmUp: Task<Void, Never>?
        }

        /// Clicks go through to the button around it.
        final class PassiveView: SCNView {
            override func hitTest(_ point: NSPoint) -> NSView? { nil }
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> PassiveView {
            let view = PassiveView()
            view.backgroundColor = .clear
            view.antialiasingMode = .multisampling4X
            view.preferredFramesPerSecond = 120 // or whatever the screen can do
            return view
        }

        func updateNSView(_ view: PassiveView, context: Context) {
            let state = context.coordinator
            // Built once Boop has started, and before anyone looks, so opening the page doesn't wait for it.
            if isVisible {
                build(in: view, state)
            } else if state.character == nil, state.warmUp == nil {
                state.warmUp = Task { [weak view] in
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    guard let view, !Task.isCancelled else { return }
                    build(in: view, state)
                }
            }
            guard let character = state.character else { return }
            if state.pose != pose {
                if isStill || !isVisible { character.show(pose) } else { character.take(pose) }
                state.pose = pose
            }
            view.isPlaying = isVisible && !isStill
            view.rendersContinuously = isVisible && !isStill
        }

        @MainActor private func build(in view: PassiveView, _ state: Coordinator) {
            guard state.character == nil else { return }
            let character = CharacterScene()
            character.show(pose)
            state.character = character
            state.pose = pose
            view.scene = character.scene
            view.pointOfView = character.camera
            view.delegate = character.puppet
            view.prepare([character.scene], completionHandler: nil)
        }

        static func dismantleNSView(_ view: PassiveView, coordinator: Coordinator) {
            coordinator.warmUp?.cancel()
            view.delegate = nil
        }
    }
}

/// Boop gives way as soon as it is pressed, not only once the click is over.
struct SquishStyle: ButtonStyle {
    let face: FaceModel

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { face.isPressed = $0 }
            .onDisappear { face.isPressed = false }
    }
}
