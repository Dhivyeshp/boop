import Foundation

/// What went wrong with a question, in terms a person can act on.
public enum ChatProblem: Equatable, Sendable {
    case badKey, billing, notAllowed, tooMany, busy, offline, interrupted
    case other(String)

    /// - Parameter body: the JSON the API sends along with an error status
    public init(status: Int, body: Data) {
        switch status {
        case 401: self = .badKey
        case 402: self = .billing
        case 403: self = .notAllowed
        case 429: self = .tooMany
        case 500...599: self = .busy
        default:
            struct Reply: Decodable {
                struct Details: Decodable { let message: String }
                let error: Details
            }
            let message = (try? JSONDecoder().decode(Reply.self, from: body))?.error.message
            self = .other(message ?? "Something went wrong (error \(status)).")
        }
    }

    public var message: String {
        switch self {
        case .badKey: return "Claude didn't accept your API key."
        case .billing: return "There is a billing problem with your Anthropic account."
        case .notAllowed: return "Your API key isn't allowed to do this."
        case .tooMany: return "Too many questions right now, or your spending limit is reached."
        case .busy: return "Claude is busy. Try again in a moment."
        case .offline: return "Can't reach Claude. Are you online?"
        case .interrupted: return "The connection was lost before the answer was finished."
        case let .other(text): return text
        }
    }
}

/// One question and its answer.
public struct ChatTurn: Identifiable, Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case answering, done, cutOff, stopped, refused
        case failed(ChatProblem)
    }

    public let id: UUID
    public let question: String
    public internal(set) var answer = ""
    public internal(set) var state = State.answering

    init(question: String) {
        id = UUID()
        self.question = question
    }

    /// Failed and declined turns are shown but not sent again: half an answer would only confuse the next one.
    var isWorthRemembering: Bool {
        switch state {
        case .done, .cutOff, .stopped: return !answer.isBlank
        case .answering, .refused, .failed: return false
        }
    }
}

/// A chat, kept in memory only.
public struct Conversation: Equatable, Sendable {
    public struct Message: Encodable, Equatable, Sendable {
        public let role: String
        public let content: String
    }

    public private(set) var turns: [ChatTurn] = []

    public init() {}

    public var isAnswering: Bool { turns.last?.state == .answering }

    /// Everything Claude needs to see to answer the last question.
    public var messages: [Message] {
        var messages = turns.filter(\.isWorthRemembering).flatMap {
            [Message(role: "user", content: $0.question), Message(role: "assistant", content: $0.answer)]
        }
        if let last = turns.last, last.state == .answering { messages.append(Message(role: "user", content: last.question)) }
        return messages
    }

    /// Returns false for an empty question, or while another is being answered.
    public mutating func ask(_ text: String) -> Bool {
        guard !isAnswering, !text.isBlank else { return false }
        turns.append(ChatTurn(question: text.trimmingCharacters(in: .whitespacesAndNewlines)))
        return true
    }

    /// Asks the last question again, in place of the failed attempt.
    public mutating func retry() -> Bool {
        guard let last = turns.last, case .failed = last.state else { return false }
        turns.removeLast()
        return ask(last.question)
    }

    public mutating func receive(_ event: ClaudeStream.Event) {
        guard isAnswering else { return }
        let last = turns.count - 1
        switch event {
        case let .text(text): turns[last].answer += text
        case .finished: turns[last].state = .done
        case .cutOff: turns[last].state = .cutOff
        case .refused:
            turns[last].answer = ""
            turns[last].state = .refused
        case let .failed(problem): turns[last].state = .failed(problem)
        }
    }

    /// Keeps what has arrived so far.
    public mutating func stop() {
        guard isAnswering else { return }
        turns[turns.count - 1].state = .stopped
    }
}

extension String {
    var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
