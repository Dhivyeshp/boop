import AppKit
import BoopCore

/// The small tools: weather, colors, Shortcuts, and what a coding assistant did today.
@MainActor
final class ToolsModel: ObservableObject {
    @Published private(set) var weather: Weather?
    @Published private(set) var weatherProblem: String?
    @Published private(set) var shortcuts: [String] = []
    @Published private(set) var assistant: AssistantUsage?
    @Published private(set) var devices: [DeviceBattery] = []

    let usage = SystemUsage()
    let mirror = MirrorModel()
    /// Shows a short message beside the camera.
    var say: ((_ symbol: String, _ text: String) -> Void)?

    private var weatherAt = Date.distantPast
    private var shortcutsAt = Date.distantPast
    private var assistantAt = Date.distantPast
    private let sampler = NSColorSampler()

    private var isSample = false

    func setVisible(_ on: Bool) {
        guard !isSample else { return }
        usage.setWatching(on)
        guard on else { return mirror.turnOff() }
        refreshWeather()
        refreshShortcuts()
        refreshAssistant()
    }

    // MARK: Weather

    var place: Weather.Place? { Settings.weatherPlace.flatMap { try? JSONDecoder().decode(Weather.Place.self, from: $0) } }

    /// Looks the city up once. Later only its rough position is sent.
    func setCity(_ name: String) async -> Bool {
        guard let url = Weather.search(name) else {
            Settings.weatherPlace = nil
            (weather, weatherProblem) = (nil, nil)
            return true
        }
        guard let data = await Web.get(url), let place = Weather.place(from: data) else { return false }
        Settings.weatherPlace = try? JSONEncoder().encode(place)
        weatherAt = .distantPast
        refreshWeather()
        return true
    }

    func refreshWeather(now: Bool = false) {
        if now { weatherAt = .distantPast }
        guard Date().timeIntervalSince(weatherAt) > 1_800, let place, let url = Weather.url(for: place, fahrenheit: Settings.usesFahrenheit) else { return }
        weatherAt = Date()
        Task {
            guard let data = await Web.get(url), let new = Weather(data) else {
                weatherAt = .distantPast
                return weatherProblem = "No weather right now"
            }
            (weather, weatherProblem) = (new, nil)
        }
    }

    // MARK: Colors

    /// Picks any color on the screen and copies it.
    func pickColor() {
        sampler.show { [weak self] color in
            guard let color = color?.usingColorSpace(.sRGB) else { return }
            let hex = HexColor.text(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
            MainActor.assumeIsolated {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(hex, forType: .string)
                self?.say?("eyedropper", "\(hex) copied")
            }
        }
    }

    // MARK: Shortcuts

    private func refreshShortcuts() {
        guard Date().timeIntervalSince(shortcutsAt) > 60 else { return }
        shortcutsAt = Date()
        Task {
            guard let data = await Shell.run("/usr/bin/shortcuts", ["list"]) else { return }
            shortcuts = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
        }
    }

    func run(shortcut name: String) {
        Task {
            let worked = await Shell.run("/usr/bin/shortcuts", ["run", name]) != nil
            say?(worked ? "checkmark.circle.fill" : "exclamationmark.triangle.fill", worked ? "\(name) is done" : "\(name) didn't finish")
        }
    }

    // MARK: Coding assistant

    /// Only the token counts are read from today's logs, and nothing leaves this Mac.
    private func refreshAssistant() {
        guard Settings.showsAssistant else { return assistant = nil }
        guard Date().timeIntervalSince(assistantAt) > 120 else { return }
        assistantAt = Date()
        Task {
            assistant = await Task.detached(priority: .utility) {
                let start = Calendar.current.startOfDay(for: Date())
                let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")
                var usage = AssistantUsage()
                let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])
                while let file = files?.nextObject() as? URL {
                    guard file.pathExtension == "jsonl",
                          let edited = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, edited >= start,
                          let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                    for line in text.split(separator: "\n") { usage.add(line: line, since: start) }
                }
                return usage
            }.value
        }
    }

    // MARK: Devices

    /// Asking takes a second or two, so it is done seldom and never while someone waits.
    func refreshDevices() async {
        guard let data = await Shell.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"]) else { return }
        let now = DeviceBattery.parse(data), low = DeviceBattery.newlyLow(now, before: devices)
        if now != devices { devices = now }
        if let device = low.first { say?(device.symbol, "\(device.name) \(device.percent)%") }
    }

    #if DEBUG
    func setSample() {
        isSample = true
        weather = Weather(Data(#"{"current":{"temperature_2m":18.6,"weather_code":2,"is_day":1},"daily":{"temperature_2m_max":[21.2],"temperature_2m_min":[9]}}"#.utf8))
        usage.setSample()
        devices = [.init(name: "AirPods Pro", percent: 72), .init(name: "Magic Mouse", percent: 14)]
        var assistant = AssistantUsage()
        assistant.add(line: #"{"timestamp":"2030-01-02T10:00:00Z","message":{"id":"a","usage":{"input_tokens":812000,"output_tokens":41000}}}"#, since: .distantPast)
        self.assistant = assistant
    }
    #endif
}

/// Plain requests without cookies or a cache on disk.
enum Web {
    static func get(_ url: URL) async -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Boop", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession(configuration: .ephemeral).data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}

extension Optional: Storable where Wrapped: Storable {
    init?(stored: Any) { self = Wrapped(stored: stored) }
    var stored: Any { self?.stored ?? Data() }
}

extension Settings {
    @Stored("weatherPlace") static var weatherPlace: Data? = nil
    @Stored("usesFahrenheit") static var usesFahrenheit = Locale.current.measurementSystem == .us
    @Stored("showsAssistant") static var showsAssistant = false
}
