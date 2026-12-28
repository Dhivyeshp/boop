import AppKit
import BoopCore

/// A question on its way to Claude, which answers in its own app, or in the browser without it. Either way with the person's own account.
@MainActor
final class ChatModel: ObservableObject {
    @Published var draft = ""
    /// Something copied that the question is about.
    @Published var topic: String?
    var question: String { topic.map { draft.isEmpty ? $0 : draft + "\n\n" + $0 } ?? draft }
    /// Goes up whenever the text field should take the keyboard.
    @Published private(set) var focusRequests = 0

    /// Whether the Claude app is on this Mac. Looked up again each time, as it can come and go.
    @Published private(set) var hasApp = false

    /// Called once the question has been handed over.
    var onAsk: (() -> Void)?
    var findApp: () -> Bool = { NSWorkspace.shared.urlForApplication(toOpen: URL(string: "claude://claude.ai/new")!) != nil }
    var open: (URL) -> Bool = { NSWorkspace.shared.open($0) }

    func focus() { focusRequests += 1 }

    func lookForApp() { hasApp = findApp() }

    func ask() {
        lookForApp()
        let places: [ClaudeLink.Place] = hasApp ? [.app, .browser] : [.browser]
        guard places.contains(where: { place in ClaudeLink.url(asking: question, in: place).map(open) ?? false }) else { return }
        draft = ""
        topic = nil
        onAsk?()
    }
}
