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
                          isHopping: face.isHopping && !isStill, isTilted: face.isTilted && !isStill))
            .accessibilityElement()
            .accessibilityLabel("Boop: \(face.mood.line)")
    }

    private struct Stage: NSViewRepresentable {
        let isVisible: Bool
        let isStill: Bool
        let pose: CharacterScene.Pose

        @MainActor final class Coordinator {
            var character: CharacterScene?
            var pose: CharacterScene.Pose?
            var livened: (Bool, Mood)?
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
            view.preferredFramesPerSecond = 30
            return view
        }

        func updateNSView(_ view: PassiveView, context: Context) {
            let state = context.coordinator
            // Built the first time it is seen, so that starting Boop stays quick.
            guard isVisible || state.character != nil else { return }
            let character = state.character ?? CharacterScene()
            if state.character == nil {
                state.character = character
                view.scene = character.scene
                view.pointOfView = character.camera
            }
            if state.pose != pose {
                character.take(pose, animated: state.pose != nil && !isStill)
                state.pose = pose
            }
            let isLively = isVisible && !isStill
            if state.livened?.0 != isLively || state.livened?.1 != pose.mood {
                character.liven(isLively, mood: pose.mood)
                state.livened = (isLively, pose.mood)
            }
            view.isPlaying = isLively
            view.rendersContinuously = isLively
        }
    }
}
