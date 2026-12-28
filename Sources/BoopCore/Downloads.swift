import Foundation

/// Recognizes the names browsers give a file while it is still coming in.
public enum Downloads {
    private static let endings = [".crdownload", ".download", ".part", ".opdownload"]

    /// The file's own name, or nil if this isn't a download in progress.
    public static func name(of file: String) -> String? {
        guard let ending = endings.first(where: { file.lowercased().hasSuffix($0) }), !file.hasPrefix(".") else { return nil }
        let name = String(file.dropLast(ending.count))
        // Chrome calls it this until it has been told where to put it.
        return name.hasPrefix("Unconfirmed ") ? "Download" : name.isEmpty ? nil : name
    }

    public static func size(_ bytes: Int64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(max(bytes, 0)), unit = 0
        while value >= 999.5, unit < units.count - 1 { (value, unit) = (value / 1000, unit + 1) }
        return (unit > 2 && value < 100 ? String(format: "%.1f", value) : String(Int(value.rounded()))) + " " + units[unit]
    }

    /// Which of these were on their way before and have arrived since. One that was given up leaves no file.
    public static func finished(before: Set<String>, now: Set<String>, files: Set<String>) -> [String] {
        before.subtracting(now).filter { files.contains($0) }.sorted()
    }
}
