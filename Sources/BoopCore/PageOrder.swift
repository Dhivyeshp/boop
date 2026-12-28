import Foundation

/// Which pages the notch has, and in what order. Pages it doesn't know yet, such as those of a newer version, come last.
public struct PageOrder: Equatable, Sendable {
    public private(set) var all: [String]
    public private(set) var hidden: Set<String>

    public init(known: [String], stored: [String] = [], hidden: [String] = []) {
        var kept: [String] = []
        for name in stored where known.contains(name) && !kept.contains(name) { kept.append(name) }
        all = kept + known.filter { !kept.contains($0) }
        self.hidden = Set(hidden).intersection(known)
        if visible.isEmpty { self.hidden = [] }
    }

    public var visible: [String] { all.filter { !hidden.contains($0) } }

    public mutating func move(_ name: String, by step: Int) {
        guard let index = all.firstIndex(of: name), all.indices.contains(index + step) else { return }
        all.swapAt(index, index + step)
    }

    /// The last page can't be hidden.
    public mutating func toggle(_ name: String) {
        if hidden.contains(name) { hidden.remove(name) } else if visible.count > 1, all.contains(name) { hidden.insert(name) }
    }

    /// The page beside this one, or nil at the end. From a hidden page it leads back to the first.
    public func neighbor(of name: String, by step: Int) -> String? {
        guard let index = visible.firstIndex(of: name) else { return visible.first }
        return visible.indices.contains(index + step) ? visible[index + step] : nil
    }
}
