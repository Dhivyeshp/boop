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
    let session = AVCaptureSession()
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
            if session.inputs.isEmpty {
                guard let camera = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else {
                    problem = "No camera found"
                    return
                }
                session.addInput(input)
            }
            isOn = true
            let session = session
            queue.async { session.startRunning() } // takes a moment
        }
    }

    private func changed() { onChange?(isOn, isOn || isAsking) }

    #if DEBUG
    /// On, but without a camera.
    func setSample() { isOn = true }
    #endif

    func turnOff() {
        if isAsking { isAsking = false }
        guard isOn else { return }
        isOn = false
        let session = session
        queue.async { session.stopRunning() }
    }
}

struct MirrorView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        view.wantsLayer = true
        if let connection = layer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
