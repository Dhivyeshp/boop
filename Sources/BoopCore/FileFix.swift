import Foundation

/// Something quick to do with files. The originals always stay as they are.
public enum FileFix: String, CaseIterable, Sendable {
    case shrink, jpg, pdf, zip

    public enum Kind: Sendable { case picture, video, other }

    public var title: String {
        switch self {
        case .shrink: return "Shrink"
        case .jpg: return "Turn Into JPG"
        case .pdf: return "Turn Into PDF"
        case .zip: return "Zip"
        }
    }

    public static func kind(of file: URL) -> Kind {
        switch file.pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "webp", "bmp": return .picture
        case "mov", "mp4", "m4v": return .video
        default: return .other
        }
    }

    /// What makes sense for all of the files.
    public static func fitting(_ files: [URL]) -> [FileFix] {
        guard !files.isEmpty else { return [] }
        let arePictures = files.allSatisfy { kind(of: $0) == .picture }
        return allCases.filter { fix in
            switch fix {
            case .shrink: return files.allSatisfy { kind(of: $0) != .other }
            case .jpg: return arePictures && !files.allSatisfy { ["jpg", "jpeg"].contains($0.pathExtension.lowercased()) }
            case .pdf: return arePictures
            case .zip: return files.contains { $0.pathExtension.lowercased() != "zip" }
            }
        }
    }

    /// The name of what comes out, without a number at the end if it can be helped.
    public static func name(for file: URL, ending: String, note: String = "", taken: Set<String> = []) -> String {
        let base = file.deletingPathExtension().lastPathComponent + note
        let names = [base] + (2...max(taken.count + 2, 2)).map { "\(base) \($0)" }
        let used = Set(taken.map { $0.lowercased() })
        return names.map { "\($0).\(ending)" }.first { !used.contains($0.lowercased()) }!
    }

    /// "72% smaller"; nil if it wasn't worth it.
    public static func saving(from before: Int, to after: Int) -> String? {
        guard before > 0, after > 0, Double(after) <= Double(before) * 0.95 else { return nil }
        return "\(min(Int((1 - Double(after) / Double(before)) * 100), 99))% smaller"
    }
}
