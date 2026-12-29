import AVFoundation
import BoopCore
import ImageIO
import UniformTypeIdentifiers

/// Makes smaller or different copies of files. They go to a temporary folder, from where they can be dragged anywhere.
enum FileFixer {
    struct Result {
        var files: [URL]
        /// What to say about it.
        var words: String
    }

    static func run(_ fix: FileFix, on files: [URL]) async -> Result? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Boop-files").appendingPathComponent(UUID().uuidString)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
        let result: Result?
        switch fix {
        case .shrink: result = await shrink(files, into: folder)
        case .jpg: result = await inBackground { convert(files, into: folder) }
        case .pdf: result = await inBackground { bind(files, into: folder) }
        case .zip: result = await zip(files, into: folder)
        }
        if result?.files.isEmpty ?? true { try? FileManager.default.removeItem(at: folder) }
        return result
    }

    private static func inBackground(_ work: @escaping () -> Result?) async -> Result? {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: work()) }
        }
    }

    private static func size(of file: URL) -> Int { (try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? Int ?? 0 }

    // MARK: Smaller

    private static func shrink(_ files: [URL], into folder: URL) async -> Result? {
        var made: [URL] = [], before = 0, after = 0
        for file in files {
            let copy: URL?
            if FileFix.kind(of: file) == .video {
                copy = await shrinkVideo(file, into: folder)
            } else {
                copy = await withCheckedContinuation { done in
                    DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: shrinkPicture(file, into: folder)) }
                }
            }
            guard let copy else { return nil }
            if FileFix.saving(from: size(of: file), to: size(of: copy)) == nil {
                try? FileManager.default.removeItem(at: copy) // it was small already
            } else {
                (before, after) = (before + size(of: file), after + size(of: copy))
                made.append(copy)
            }
        }
        return Result(files: made, words: FileFix.saving(from: before, to: after) ?? "Already small")
    }

    private static func shrinkPicture(_ file: URL, into folder: URL) -> URL? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        // A JPG can't be see-through, so those stay PNGs and only lose pixels.
        let isClear = file.pathExtension.lowercased() == "png" && facts?[kCGImagePropertyHasAlpha] as? Bool == true
        return write(source, as: isClear ? .png : .jpeg, quality: 0.7, longest: isClear ? 1_400 : 2_400,
                     to: place(for: file, ending: isClear ? "png" : "jpg", note: " small", in: folder))
    }

    private static func shrinkVideo(_ file: URL, into folder: URL) async -> URL? {
        guard let export = AVAssetExportSession(asset: AVURLAsset(url: file), presetName: AVAssetExportPreset1280x720) else { return nil }
        let copy = place(for: file, ending: "mp4", note: " small", in: folder)
        export.outputURL = copy
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = true
        await withCheckedContinuation { done in export.exportAsynchronously { done.resume() } }
        return export.status == .completed ? copy : nil
    }

    // MARK: Different

    private static func convert(_ files: [URL], into folder: URL) -> Result? {
        var made: [URL] = []
        for file in files {
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let copy = write(source, as: .jpeg, quality: 0.9, to: place(for: file, ending: "jpg", in: folder)) else { return nil }
            made.append(copy)
        }
        return Result(files: made, words: "JPG made")
    }

    /// Turned the right way up, with white behind anything see-through.
    private static func write(_ source: CGImageSource, as type: UTType, quality: Double, longest: Int? = nil, to file: URL) -> URL? {
        guard let target = CGImageDestinationCreateWithURL(file as CFURL, type.identifier as CFString, 1, nil) else { return nil }
        var options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        if type == .jpeg { options[kCGImageDestinationBackgroundColor] = CGColor(red: 1, green: 1, blue: 1, alpha: 1) }
        if let longest { options[kCGImageDestinationImageMaxPixelSize] = longest }
        CGImageDestinationAddImageFromSource(target, source, 0, options as CFDictionary)
        return CGImageDestinationFinalize(target) ? file : nil
    }

    /// One page for each picture, as large as a sheet of paper.
    private static func bind(_ files: [URL], into folder: URL) -> Result? {
        guard let first = files.first else { return nil }
        let file = place(for: first, ending: "pdf", in: folder)
        guard let pages = CGContext(file as CFURL, mediaBox: nil, nil) else { return nil }
        for picture in files {
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                           kCGImageSourceThumbnailMaxPixelSize: 3_000] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil),
                  let upright = CGImageSourceCreateThumbnailAtIndex(source, 0, options), let image = squeezed(upright) else { return nil }
            let scale = 842 / Double(max(image.width, image.height)) // the long side of A4
            var page = CGRect(x: 0, y: 0, width: Double(image.width) * scale, height: Double(image.height) * scale)
            pages.beginPage(mediaBox: &page)
            pages.draw(image, in: page)
            pages.endPage()
        }
        pages.closePDF()
        return Result(files: [file], words: "PDF made")
    }

    /// Goes into the PDF as a JPG, or it would be many times as large.
    private static func squeezed(_ image: CGImage) -> CGImage? {
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.85,
                                                   kCGImageDestinationBackgroundColor: CGColor(red: 1, green: 1, blue: 1, alpha: 1)] as CFDictionary)
        guard CGImageDestinationFinalize(target), let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// Without the hidden extras that show up as odd files on other systems.
    private static let plain = ["--norsrc", "--noextattr", "--noacl"]

    private static func zip(_ files: [URL], into folder: URL) async -> Result? {
        guard let first = files.first else { return nil }
        let file = folder.appendingPathComponent(files.count > 1 ? "\(files.count) files.zip" : FileFix.name(for: first, ending: "zip"))
        if files.count == 1 {
            // A folder goes in as a folder. For a file, the same option would add the folder it is in.
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: first.path, isDirectory: &isFolder)
            guard await Shell.run("/usr/bin/ditto", ["-c", "-k"] + plain + (isFolder.boolValue ? ["--keepParent"] : []) + [first.path, file.path]) != nil else { return nil }
            return Result(files: [file], words: "Zipped")
        }
        // Gathered in one folder first. On the same disk that takes no space.
        let pile = folder.appendingPathComponent("pile")
        defer { try? FileManager.default.removeItem(at: pile) }
        let isGathered = await inBackground {
            do {
                try FileManager.default.createDirectory(at: pile, withIntermediateDirectories: true)
                for item in files {
                    let ending = item.pathExtension
                    let copy = FileManager.default.fileExists(atPath: pile.appendingPathComponent(item.lastPathComponent).path) && !ending.isEmpty
                        ? place(for: item, ending: ending, in: pile) : pile.appendingPathComponent(item.lastPathComponent)
                    try FileManager.default.copyItem(at: item, to: copy)
                }
                return Result(files: [], words: "")
            } catch { return nil }
        } != nil
        guard isGathered, await Shell.run("/usr/bin/ditto", ["-c", "-k"] + plain + [pile.path, file.path]) != nil else { return nil }
        return Result(files: [file], words: "Zipped")
    }

    private static func place(for file: URL, ending: String, note: String = "", in folder: URL) -> URL {
        let taken = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        return folder.appendingPathComponent(FileFix.name(for: file, ending: ending, note: note, taken: taken))
    }
}
