import AppKit
import BoopCore

/// A question on its way to Claude, which answers in the browser with the person's own account.
@MainActor
final class ChatModel: ObservableObject {
    @Published var draft = ""
    /// Goes up whenever the text field should take the keyboard.
    @Published private(set) var focusRequests = 0

    /// Called once the question has been handed over.
    var onAsk: (() -> Void)?
    var open: (URL) -> Bool = { NSWorkspace.shared.open($0) }

    func focus() { focusRequests += 1 }

    func ask() {
        guard let url = ClaudeLink.url(asking: draft), open(url) else { return }
        draft = ""
        onAsk?()
    }
}
