import Foundation

/// The battery of something wireless.
public struct DeviceBattery: Identifiable, Equatable, Sendable {
    public static let lowAt = 15

    public let name: String
    public let percent: Int
    public var id: String { name }

    public init(name: String, percent: Int) { (self.name, self.percent) = (name, percent) }

    public var symbol: String {
        let name = name.lowercased()
        if name.contains("mouse") { return "computermouse" }
        if name.contains("trackpad") { return "rectangle.and.hand.point.up.left" }
        if name.contains("keyboard") { return "keyboard" }
        return name.contains("airpods") || name.contains("beats") || name.contains("phone") || name.contains("buds") ? "headphones" : "battery.50"
    }

    /// Reads what `system_profiler SPBluetoothDataType -json` says about connected devices. Of two earbuds the emptier one counts.
    public static func parse(_ data: Data) -> [DeviceBattery] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let controllers = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        return controllers.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }.flatMap { $0 }.compactMap { name, details in
            guard let details = details as? [String: Any] else { return nil }
            let levels = ["Main", "Left", "Right"].compactMap { key in
                (details["device_batteryLevel" + key] as? String).flatMap { Int($0.filter(\.isNumber)) }
            }
            return levels.min().map { DeviceBattery(name: name, percent: $0) }
        }.sorted { $0.name < $1.name }
    }

    /// Those that have run low since the last look.
    public static func newlyLow(_ now: [DeviceBattery], before: [DeviceBattery]) -> [DeviceBattery] {
        now.filter { device in
            device.percent <= lowAt && (before.first { $0.name == device.name }?.percent ?? 100) > lowAt
        }
    }
}
