import SwiftUI

/// Type a question here, read the answer in the Claude app or the browser.
struct ChatView: View {
    @ObservedObject var chat: ChatModel
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                TextField("Ask Claude", text: $chat.draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($isFocused)
                    .onSubmit(chat.ask)
                Button(action: chat.ask) { Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold)) }
                    .buttonStyle(RoundButtonStyle(size: 30, isProminent: true))
                    .disabled(chat.question.isEmpty)
                    .opacity(chat.question.isEmpty ? 0.4 : 1)
                    .help("Ask")
                    .accessibilityLabel("Ask")
            }
            .padding(.leading, 16)
            .padding(.trailing, 5)
            .frame(height: 40)
            .background(GlassPane(shape: Capsule(), strength: isFocused ? 1.2 : 0.7))
            if let topic = chat.topic {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard").foregroundStyle(.secondary)
                    Text(topic.split(whereSeparator: \.isNewline).joined(separator: " ")).lineLimit(1).truncationMode(.tail)
                    Button { chat.topic = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain).help("Leave it out").accessibilityLabel("Leave it out")
                }
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 14)
            }
            Label(chat.hasApp ? "Opens in the Claude app" : "Opens in your browser, with your own Claude account", systemImage: "arrow.up.forward")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .onChange(of: chat.focusRequests) { _ in isFocused = true }
    }
}
