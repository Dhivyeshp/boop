import BoopCore
import Foundation

/// The quick notes and their file. What is typed is saved a moment later, and at once when the notch closes or Boop quits.
@MainActor
final class NotesModel: ObservableObject {
    @Published private(set) var book = Notebook(now: Date())
    @Published private(set) var problem: String?
    /// Goes up whenever the text should take the keyboard.
    @Published private(set) var focusRequests = 0
    /// Another note is in the editor now, so undoing must not reach back into the last one.
    var onSwitch: (() -> Void)?
    @Published var search = ""
    var found: [Note] { book.found(search) }

    private var file: URL?
    private var isSaved = true
    private var saving: Task<Void, Never>?

    nonisolated static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Boop", isDirectory: true)
    }

    func start(in folder: URL = NotesModel.folder) {
        let file = folder.appendingPathComponent("notes.json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                let data = try Data(contentsOf: file)
                do {
                    book = try Notebook(stored: data, now: Date())
                } catch {
                    // Put aside, never written over.
                    let aside = folder.appendingPathComponent("notes-damaged-\(Int(Date().timeIntervalSince1970)).json")
                    try FileManager.default.moveItem(at: file, to: aside)
                    problem = "Your notes couldn't be read. The file was kept as \(aside.lastPathComponent)."
                }
            }
            self.file = file
        } catch {
            // Without a file nothing is saved, so say so.
            problem = "Notes can't be saved: \(error.localizedDescription)"
        }
    }

    func focus() { focusRequests += 1 }

    func write(_ text: String) { change { $0.write(text, now: Date()) } }
    func append(_ text: String) { change { $0.append(text, now: Date()) } }
    func add() { change { $0.add(now: Date()) } }
    func select(_ id: UUID) { change { $0.select(id) } }
    func removeCurrent() { change { $0.removeCurrent(now: Date()) } }
    func restore() { change { $0.restore() } }

    private func change(_ body: (inout Notebook) -> Void) {
        var next = book
        body(&next)
        guard next != book else { return }
        let isOther = next.selected != book.selected
        book = next
        isSaved = false
        if isOther {
            onSwitch?()
            focus()
        }
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            if !Task.isCancelled { self?.save() }
        }
    }

    func save() {
        guard !isSaved, let file else { return }
        saving?.cancel()
        do {
            try book.stored().write(to: file, options: .atomic)
            isSaved = true
            problem = nil
        } catch {
            problem = "Notes can't be saved: \(error.localizedDescription)"
        }
    }

    #if DEBUG
    func setSample(_ texts: [String]) {
        for text in texts.reversed() {
            book.add(now: Date())
            book.write(text, now: Date())
        }
    }
    #endif
}
