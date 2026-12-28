import AppKit
import BoopCore
import Carbon.HIToolbox
import CoreAudio
import CoreMediaIO
import Network

/// Small messages beside the camera about things that just changed. Each kind can be turned off.
@MainActor
final class Alerts {
    var say: ((_ symbol: String, _ text: String) -> Void)?
    var onDownload: ((Activity?) -> Void)?
    /// How often to look at things macOS doesn't announce.
    var isSaving = false

    private let microphone = InUse(.microphone), camera = InUse(.camera)
    private let network = NWPathMonitor()
    private var isOnline: Bool?
    private var capsTimer: Timer?
    private var isCapsOn = false
    private var layout: String?
    private var minute: Timer?
    private var minutes = 0
    private var breaks = BreakReminders()
    private let downloads = DownloadWatch()
    /// Called now and then, for things that are slow to ask about.
    var onQuarterHour: (() -> Void)?

    func start() {
        microphone.onChange = { [weak self] on in if Settings.alertsMedia { self?.say?(on ? "mic.fill" : "mic.slash", on ? "Microphone on" : "Microphone off") } }
        camera.onChange = { [weak self] on in if Settings.alertsMedia { self?.say?(on ? "video.fill" : "video.slash", on ? "Camera on" : "Camera off") } }
        network.pathUpdateHandler = { [weak self] path in
            let isOnline = path.status == .satisfied
            Task { @MainActor in self?.networkChanged(isOnline) }
        }
        network.start(queue: DispatchQueue(label: "network"))
        layout = Self.currentLayout()
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.layoutChanged() }
        }
        downloads.onChange = { [weak self] in self?.onDownload?($0) }
        downloads.onFinish = { [weak self] in self?.say?("checkmark.circle.fill", $0) }
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.minutePassed() } }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        minute = timer
        sync()
    }

    /// Follows the settings.
    func sync() {
        microphone.setWatching(Settings.alertsMedia)
        camera.setWatching(Settings.alertsMedia)
        downloads.setWatching(Settings.alertsDownloads)
        if Settings.alertsKeyboard, capsTimer == nil {
            isCapsOn = Self.capsLock
            // Hearing about keys needs Accessibility. Asking for the state of one doesn't.
            let timer = Timer(timeInterval: isSaving ? 1.5 : 0.5, repeats: true) { [weak self] _ in Task { @MainActor in self?.checkCaps() } }
            timer.tolerance = 0.3
            RunLoop.main.add(timer, forMode: .common)
            capsTimer = timer
        } else if !Settings.alertsKeyboard {
            capsTimer?.invalidate()
            capsTimer = nil
        }
    }

    func setSaving(_ on: Bool) {
        guard on != isSaving else { return }
        isSaving = on
        capsTimer?.invalidate()
        capsTimer = nil
        sync()
    }

    private func networkChanged(_ isOnline: Bool) {
        defer { self.isOnline = isOnline }
        guard let before = self.isOnline, before != isOnline, Settings.alertsNetwork else { return }
        say?(isOnline ? "wifi" : "wifi.slash", isOnline ? "Back online" : "Offline")
    }

    private static var capsLock: Bool { CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift) }

    private func checkCaps() {
        let now = Self.capsLock
        guard now != isCapsOn else { return }
        isCapsOn = now
        say?(now ? "capslock.fill" : "capslock", now ? "Caps Lock" : "Caps Lock off")
    }

    private static func currentLayout() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(), let name = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) else { return nil }
        return Unmanaged<CFString>.fromOpaque(name).takeUnretainedValue() as String
    }

    private func layoutChanged() {
        let now = Self.currentLayout()
        guard now != layout else { return }
        layout = now
        if Settings.alertsKeyboard, let now { say?("keyboard", now) }
    }

    /// How long there was no event of any kind from the keyboard, pointer or trackpad.
    static var idle: TimeInterval {
        CGEventType(rawValue: ~0).map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) } ?? 0
    }

    private func minutePassed() {
        minutes += 1
        if minutes % 15 == 1 { onQuarterHour?() }
        let kinds = Set(Settings.breaks.compactMap { BreakReminders.Kind(rawValue: $0) })
        if let kind = breaks.tick(60, idle: Self.idle, on: kinds) { say?(kind.symbol, kind.text) }
    }
}

extension Settings {
    @Stored("alertsMedia") static var alertsMedia = true
    @Stored("alertsNetwork") static var alertsNetwork = true
    @Stored("alertsKeyboard") static var alertsKeyboard = false
    @Stored("alertsDevices") static var alertsDevices = true
    @Stored("alertsDownloads") static var alertsDownloads = false
    @Stored("breaks") static var breaks: [String] = []
}

/// Tells when any app starts or stops using a microphone or a camera. It only sees that they are in use, never what they pick up.
@MainActor
private final class InUse {
    enum Kind { case microphone, camera }

    var onChange: ((Bool) -> Void)?
    private let kind: Kind
    private var devices: [UInt32] = []
    private var isOn = false
    private var isWatching = false
    private var settling: Task<Void, Never>?
    private lazy var block: (UInt32, UnsafePointer<AudioObjectPropertyAddress>) -> Void = { [weak self] _, _ in Task { @MainActor in self?.changed() } }
    private lazy var cameraBlock: CMIOObjectPropertyListenerBlock = { [weak self] _, _ in Task { @MainActor in self?.changed() } }

    init(_ kind: Kind) { self.kind = kind }

    func setWatching(_ on: Bool) {
        guard on != isWatching else { return }
        isWatching = on
        if on { listenForDevices() }
        attach()
        isOn = on && anyInUse()
    }

    /// Calls start and stop the microphone a few times in a row, so wait until it has settled.
    private func changed() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let self, !Task.isCancelled, self.isWatching else { return }
            self.attach()
            let now = self.anyInUse()
            guard now != self.isOn else { return }
            self.isOn = now
            self.onChange?(now)
        }
    }

    // The two frameworks have the same shape under different names.
    private static var audioDevices = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private static var audioRunning = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private static var cameras = CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal), mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    private static var cameraRunning = CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard), mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard))

    private var isListening = false

    private func listenForDevices() {
        guard !isListening else { return }
        isListening = true
        switch kind {
        case .microphone: AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &Self.audioDevices, .main, block)
        case .camera: CMIOObjectAddPropertyListenerBlock(CMIOObjectID(kCMIOObjectSystemObject), &Self.cameras, .main, cameraBlock)
        }
    }

    private func attach() {
        let now = isWatching ? list() : []
        for id in devices where !now.contains(id) {
            switch kind {
            case .microphone: AudioObjectRemovePropertyListenerBlock(id, &Self.audioRunning, .main, block)
            case .camera: CMIOObjectRemovePropertyListenerBlock(id, &Self.cameraRunning, .main, cameraBlock)
            }
        }
        for id in now where !devices.contains(id) {
            switch kind {
            case .microphone: AudioObjectAddPropertyListenerBlock(id, &Self.audioRunning, .main, block)
            case .camera: CMIOObjectAddPropertyListenerBlock(id, &Self.cameraRunning, .main, cameraBlock)
            }
        }
        devices = now
    }

    private func list() -> [UInt32] {
        switch kind {
        case .microphone:
            var size = UInt32(0)
            let system = AudioObjectID(kAudioObjectSystemObject)
            guard AudioObjectGetPropertyDataSize(system, &Self.audioDevices, 0, nil, &size) == noErr else { return [] }
            var ids = [AudioObjectID](repeating: 0, count: Int(size) / 4)
            guard AudioObjectGetPropertyData(system, &Self.audioDevices, 0, nil, &size, &ids) == noErr else { return [] }
            // A device that also plays sound counts as running while it only does that, so those are left out.
            return ids.filter { Self.hasStreams($0, kAudioDevicePropertyScopeInput) && !Self.hasStreams($0, kAudioDevicePropertyScopeOutput) }
        case .camera:
            var size = UInt32(0), used = UInt32(0)
            let system = CMIOObjectID(kCMIOObjectSystemObject)
            guard CMIOObjectGetPropertyDataSize(system, &Self.cameras, 0, nil, &size) == noErr, size > 0 else { return [] }
            var ids = [CMIOObjectID](repeating: 0, count: Int(size) / 4)
            guard CMIOObjectGetPropertyData(system, &Self.cameras, 0, nil, size, &used, &ids) == noErr else { return [] }
            return ids
        }
    }

    private static func hasStreams(_ id: AudioObjectID, _ scope: AudioObjectPropertyScope) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: scope, mElement: kAudioObjectPropertyElementMain), size = UInt32(0)
        return AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr && size > 0
    }

    private func anyInUse() -> Bool {
        devices.contains { id in
            var isRunning = UInt32(0), size = UInt32(4), used = UInt32(0)
            switch kind {
            case .microphone: return AudioObjectGetPropertyData(id, &Self.audioRunning, 0, nil, &size, &isRunning) == noErr && isRunning != 0
            case .camera: return CMIOObjectGetPropertyData(id, &Self.cameraRunning, 0, nil, size, &used, &isRunning) == noErr && isRunning != 0
            }
        }
    }
}

/// Watches the Downloads folder for files browsers haven't finished yet.
@MainActor
private final class DownloadWatch {
    var onChange: ((Activity?) -> Void)?
    var onFinish: ((String) -> Void)?

    private let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    private var source: DispatchSourceFileSystemObject?
    private var names: Set<String> = []
    private var timer: Timer?

    func setWatching(_ on: Bool) {
        guard on != (source != nil) else { return }
        guard on else {
            source?.cancel()
            source = nil
            stopCounting()
            names = []
            onChange?(nil)
            return
        }
        // macOS asks for permission here, the first time.
        let handle = open(folder.path, O_EVTONLY)
        guard handle >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: handle, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.look() } }
        source.setCancelHandler { close(handle) }
        source.resume()
        self.source = source
        look()
    }

    private func look() {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        // Left behind by a download that broke off long ago, it isn't on its way anymore.
        let coming = files.filter { file in
            guard Downloads.name(of: file) != nil else { return false }
            return Date().timeIntervalSince(edited(folder.appendingPathComponent(file)) ?? .distantPast) < 120
        }
        let now = Set(coming.compactMap(Downloads.name))
        for name in Downloads.finished(before: names, now: now, files: Set(files)) { onFinish?(name) }
        names = now
        guard let file = coming.first, let name = Downloads.name(of: file) else {
            stopCounting()
            onChange?(nil)
            return
        }
        let bytes = coming.reduce(Int64(0)) { $0 + size(folder.appendingPathComponent($1)) }
        onChange?(.download(name: name, size: Downloads.size(bytes)))
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in self?.look() } }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopCounting() {
        timer?.invalidate()
        timer = nil
    }

    /// Safari keeps the file inside a folder named after it.
    private func parts(_ url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? [url]
    }

    private func size(_ url: URL) -> Int64 {
        parts(url).reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    private func edited(_ url: URL) -> Date? {
        parts(url).compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max()
    }
}
