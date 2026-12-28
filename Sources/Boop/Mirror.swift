import AVFoundation
import SwiftUI

/// The camera's picture, the way a mirror shows it. Nothing is recorded, and the camera is off as soon as it is out of sight.
@MainActor
final class MirrorModel: ObservableObject {
    @Published private(set) var isOn = false { didSet { changed() } }
    /// Waiting for an answer about the camera, which macOS asks for in a window of its own.
    private var isAsking = false { didSet { changed() } }
    /// Told whether the mirror is on, and whether the notch should stay open for it.
    var onChange: ((_ isOn: Bool, _ needsNotch: Bool) -> Void)?
    @Published private(set) var problem: String?
    /// What the camera sees, once it has woken up.
    @Published private(set) var picture: AVCaptureVideoPreviewLayer?
    /// Goes up whenever the mirror is turned on or off, so a camera that wakes up too late is sent back to sleep.
    private var turn = 0
    private let queue = DispatchQueue(label: "mirror")

    func turnOn() {
        guard !isOn, !isAsking else { return }
        problem = nil
        isAsking = true
        Task {
            let isAllowed = await AVCaptureDevice.requestAccess(for: .video)
            // Turned off while macOS was asking: the camera must not come on with nothing to see it by.
            guard isAsking else { return }
            defer { isAsking = false }
            guard isAllowed else {
                problem = "Allow the camera in Privacy & Security"
                return SystemPane.camera.open()
            }
            wake { AVCaptureDevice.default(for: .video).flatMap { try? AVCaptureDeviceInput(device: $0) } }
        }
    }

    /// Everything is new each time, and put together before it starts. A session that is started again while
    /// its picture is being taken off or put on can hang.
    private func wake(_ camera: @escaping () -> AVCaptureInput?) {
        problem = nil
        isOn = true
        turn += 1
        let turn = turn
        queue.async { [weak self] in
            let session = AVCaptureSession(), input = camera()
            if let input, session.canAddInput(input) { session.addInput(input) }
            let picture = AVCaptureVideoPreviewLayer(session: session)
            picture.videoGravity = .resizeAspectFill
            if let connection = picture.connection, connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            if !session.inputs.isEmpty { session.startRunning() } // takes a moment
            let isRunning = session.isRunning
            DispatchQueue.main.async {
                guard let self, self.turn == turn else { return self?.sleep(picture) ?? session.stopRunning() }
                if isRunning {
                    self.picture = picture
                } else {
                    self.isOn = false
                    self.problem = input == nil ? "No camera found" : "The camera didn't start. Another app may be using it"
                }
            }
        }
    }

    private func sleep(_ picture: AVCaptureVideoPreviewLayer) {
        queue.async { picture.session?.stopRunning() }
    }

    private func changed() { onChange?(isOn, isOn || isAsking) }

    #if DEBUG
    /// On, but without a camera.
    func setSample() { isOn = true }
    func setSample(_ camera: @escaping () -> AVCaptureInput?) { wake(camera) }
    #endif

    func turnOff() {
        if isAsking { isAsking = false }
        guard isOn else { return }
        turn += 1
        isOn = false
        if let picture { sleep(picture) }
        picture = nil
    }
}

struct MirrorView: NSViewRepresentable {
    let picture: AVCaptureVideoPreviewLayer

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.layer = picture
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if view.layer !== picture { view.layer = picture }
    }
}
