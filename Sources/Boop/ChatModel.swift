import BoopCore
import Foundation

/// The quick chat. It goes on answering while the notch is closed.
@MainActor
final class ChatModel: ObservableObject {
    @Published private(set) var conversation = Conversation()
    @Published private(set) var hasKey = false
    @Published private(set) var keyProblem: String?
    @Published var draft = ""
    /// Goes up whenever the text field should take the keyboard.
    @Published private(set) var focusRequests = 0

    /// Called when the first question is asked and when the chat is cleared.
    var onEmptyChange: ((Bool) -> Void)?

    var client = ClaudeClient()
    var readKey: @Sendable () -> String? = { KeyStore.read() }
    private var answering: Task<Void, Never>?

    func start() { hasKey = KeyStore.hasKey }

    func focus() { focusRequests += 1 }

    // MARK: Key

    func save(key text: String) {
        guard let key = ClaudeRequest.cleanKey(text) else {
            keyProblem = "That doesn't look like a Claude API key. They start with sk-ant-."
            return
        }
        guard KeyStore.save(key) else {
            keyProblem = "The Keychain didn't accept the key."
            return
        }
        keyProblem = nil
        hasKey = true
    }

    func removeKey() {
        clear()
        KeyStore.remove()
        hasKey = false
    }

    // MARK: Chat

    func ask() {
        guard conversation.ask(draft) else { return }
        draft = ""
        onEmptyChange?(false)
        answer()
    }

    func retry() {
        if conversation.retry() { answer() }
    }

    func stop() {
        answering?.cancel()
        conversation.stop()
    }

    func clear() {
        answering?.cancel()
        conversation = Conversation()
        onEmptyChange?(true)
    }

    private func answer() {
        let (question, client, readKey) = (conversation, client, readKey)
        answering = Task { [weak self] in
            let key = await Task.detached { readKey() }.value
            guard !Task.isCancelled else { return }
            guard let key else {
                self?.conversation.receive(.failed(.other("Boop couldn't read your key from the Keychain.")))
                return
            }
            await client.answer(question, key: key) { event in
                // A stopped answer may still have a piece on its way, which isn't part of the next one.
                if !Task.isCancelled { self?.conversation.receive(event) }
            }
        }
    }

    #if DEBUG
    func setSample(hasKey: Bool, _ exchanges: [(String, [ClaudeStream.Event])] = []) {
        self.hasKey = hasKey
        for (question, events) in exchanges {
            _ = conversation.ask(question)
            events.forEach { conversation.receive($0) }
        }
        onEmptyChange?(exchanges.isEmpty)
    }
    #endif
}
