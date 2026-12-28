import BoopCore
import SceneKit
import SwiftUI

/// The 3D Boop, moved by the same moods and habits as the flat face. It only renders while someone can see it.
struct CharacterView: View {
    @ObservedObject var face: FaceModel
    var isVisible = true
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        Stage(isVisible: isVisible, power: face.power, isStill: isStill, outfit: face.outfit,
              pose: .init(mood: face.mood, gaze: isStill ? .zero : face.gaze, isBlinking: face.isBlinking,
                          isHopping: face.isHopping && !isStill, isTilted: face.isTilted && !isStill,
                          isPressed: face.isPressed && !isStill, boops: face.boops))
            .accessibilityElement()
            .accessibilityLabel("Boop: \(face.mood.line)")
    }

    private struct Stage: NSViewRepresentable {
        let isVisible: Bool
        let power: PowerBudget
        let isStill: Bool
        let outfit: Outfit
        let pose: CharacterPose

        @MainActor final class Coordinator {
            var character: CharacterScene?
            var pose: CharacterPose?
            var outfit: Outfit?
            var change: Task<Void, Never>?
            var warmUp: Task<Void, Never>?
            var isResting = false
            var isWanted = false
            var wasInSight = false
            var power = PowerBudget.pluggedIn

            /// Only as many frames as there is something to see, and none at all when there isn't.
            func pace(_ view: SCNView) {
                // Covered only counts once macOS has called it visible before, so a doubtful answer never freezes Boop.
                let isVisibleNow = view.window?.occlusionState.contains(.visible) ?? false
                wasInSight = wasInSight || isVisibleNow
                let isInSight = view.window != nil && (isVisibleNow || !wasInSight)
                let rate = isWanted && isInSight ? (isResting ? power.idle : power.lively) : 0
                if rate > 0, view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
                character?.puppet.run(rate > 0)
                view.isPlaying = rate > 0
                view.rendersContinuously = rate > 0
            }
        }

        /// Clicks go through to the button around it.
        final class PassiveView: SCNView {
            override func hitTest(_ point: NSPoint) -> NSView? { nil }

            var onSight: (() -> Void)?
            private var observer: NSObjectProtocol?

            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                if let observer { NotificationCenter.default.removeObserver(observer) }
                observer = window.map {
                    NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: $0, queue: .main) { [weak self] _ in
                        self?.onSight?()
                    }
                }
                onSight?()
            }

            deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> PassiveView {
            let view = PassiveView()
            view.backgroundColor = .clear
            view.antialiasingMode = .multisampling4X
            let state = context.coordinator
            view.onSight = { [weak view, weak state] in
                MainActor.assumeIsolated { if let view { state?.pace(view) } }
            }
            return view
        }

        func updateNSView(_ view: PassiveView, context: Context) {
            let state = context.coordinator
            if state.character != nil, state.outfit != outfit { // means new fur
                if isVisible {
                    // The old one stays for a moment: while a color is being picked, there is a new one for every move.
                    state.change?.cancel()
                    state.change = Task { [weak view] in
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        guard let view, !Task.isCancelled else { return }
                        state.character = nil
                        build(in: view, state)
                        state.isResting = false
                        state.pace(view)
                    }
                } else {
                    state.character = nil
                }
            }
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
                state.isResting = false
            }
            state.isWanted = isVisible && !isStill
            state.power = power
            state.pace(view)
        }

        @MainActor private func build(in view: PassiveView, _ state: Coordinator) {
            guard state.character == nil else { return }
            let character = CharacterScene(outfit)
            character.show(pose)
            state.character = character
            state.outfit = outfit
            state.pose = pose
            view.scene = character.scene
            view.pointOfView = character.camera
            view.delegate = character.puppet
            character.puppet.onRest = { [weak view, weak state] isResting in
                MainActor.assumeIsolated {
                    guard let view, let state else { return }
                    state.isResting = isResting
                    state.pace(view)
                }
            }
            view.prepare([character.scene], completionHandler: nil)
        }

        static func dismantleNSView(_ view: PassiveView, coordinator: Coordinator) {
            coordinator.warmUp?.cancel()
            coordinator.change?.cancel()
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
