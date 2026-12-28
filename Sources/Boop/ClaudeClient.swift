import BoopCore
import Foundation

/// Sends a question and passes the answer on as it arrives.
struct ClaudeClient: Sendable {
    var url = ClaudeRequest.url

    /// Nothing about a chat is cached or written to disk.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 90 // between two pieces of the answer
        return URLSession(configuration: configuration)
    }()

    /// Always ends with an event other than text, unless cancelled.
    func answer(_ conversation: Conversation, key: String, onEvent: @MainActor (ClaudeStream.Event) -> Void) async {
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.allHTTPHeaderFields = ClaudeRequest.headers(key: key)
            request.httpBody = try ClaudeRequest.body(for: conversation)
            let (bytes, response) = try await Self.session.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                var body = Data()
                for try await byte in bytes.prefix(20_000) { body.append(byte) }
                await onEvent(.failed(ChatProblem(status: status, body: body)))
                return
            }
            for try await line in bytes.lines {
                guard let event = ClaudeStream.event(in: line) else { continue }
                await onEvent(event)
                if case .text = event { continue }
                return
            }
            await onEvent(.failed(.interrupted))
        } catch {
            guard !Task.isCancelled else { return }
            let isOffline = [.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed].contains((error as? URLError)?.code)
            await onEvent(.failed(isOffline ? .offline : .interrupted))
        }
    }
}
