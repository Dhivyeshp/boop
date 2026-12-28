import Foundation

public struct Note: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var text: String
    public var edited: Date

    public init(id: UUID = UUID(), text: String = "", edited: Date) {
        (self.id, self.text, self.edited) = (id, text, edited)
    }

    public var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

    /// The first line with something on it.
    public var title: String {
        let line = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }
        return line.map { String($0.trimmingCharacters(in: .whitespaces).prefix(60)) } ?? "New note"
    }
}

/// A few quick notes, newest first. There is always one to type in, and blank ones don't pile up.
public struct Notebook: Equatable, Sendable {
    public private(set) var notes: [Note]
    public private(set) var selected: UUID
    /// The last note that was deleted, and where it was, until the next one is.
    public private(set) var removed: (note: Note, index: Int)?

    public init(now: Date) {
        let note = Note(edited: now)
        notes = [note]
        selected = note.id
    }

    public static func == (a: Notebook, b: Notebook) -> Bool {
        a.notes == b.notes && a.selected == b.selected && a.removed?.note == b.removed?.note
    }

    public var current: Note { notes.first { $0.id == selected } ?? notes[0] }

    /// Notes with every word that was typed, or all of them.
    public func found(_ search: String) -> [Note] {
        let words = search.split(whereSeparator: \.isWhitespace)
        return notes.filter { note in words.allSatisfy { note.text.localizedCaseInsensitiveContains($0) } }
    }

    /// Puts text at the end of the current note.
    public mutating func append(_ text: String, now: Date) {
        let old = current.text
        write(old.isEmpty || old.hasSuffix("\n") ? old + text : old + "\n" + text, now: now)
    }

    public mutating func write(_ text: String, now: Date) {
        guard let index = notes.firstIndex(where: { $0.id == selected }), notes[index].text != text else { return }
        notes[index].text = text
        notes[index].edited = now
    }

    public mutating func select(_ id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        selected = id
        notes.removeAll { $0.isBlank && $0.id != id }
    }

    public mutating func add(now: Date) {
        guard !current.isBlank else { return }
        let note = Note(edited: now)
        notes.insert(note, at: 0)
        select(note.id)
    }

    public mutating func removeCurrent(now: Date) {
        guard let index = notes.firstIndex(where: { $0.id == selected }) else { return }
        let note = notes.remove(at: index)
        if !note.isBlank { removed = (note, index) }
        if notes.isEmpty { notes = [Note(edited: now)] }
        selected = notes[min(index, notes.count - 1)].id
    }

    public mutating func restore() {
        guard let removed else { return }
        notes.insert(removed.note, at: min(removed.index, notes.count))
        self.removed = nil
        select(removed.note.id)
    }

    // MARK: On disk

    private struct File: Codable {
        var notes: [Note]
        var selected: UUID?
    }

    public func stored() throws -> Data {
        try JSONEncoder().encode(File(notes: notes.filter { !$0.isBlank }, selected: current.isBlank ? nil : selected))
    }

    /// Throws when the file is damaged, so that it isn't mistaken for an empty notebook and written over.
    public init(stored: Data, now: Date) throws {
        let file = try JSONDecoder().decode(File.self, from: stored)
        self.init(now: now)
        guard let first = file.notes.first else { return }
        notes = file.notes
        selected = file.notes.first { $0.id == file.selected }?.id ?? first.id
    }
}
