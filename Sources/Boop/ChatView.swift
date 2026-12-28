import BoopCore
import SwiftUI

/// Ask Claude something without leaving what you're doing.
struct ChatView: View {
    @ObservedObject var chat: ChatModel

    var body: some View {
        if chat.hasKey {
            VStack(spacing: 10) {
                if chat.conversation.turns.isEmpty {
                    Text("What do you want to know?")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        .frame(maxHeight: .infinity)
                } else {
                    TurnList(chat: chat)
                }
                QuestionField(chat: chat)
            }
        } else {
            KeyForm(chat: chat)
        }
    }
}

private struct QuestionField: View {
    @ObservedObject var chat: ChatModel
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            TextField("Ask Claude", text: $chat.draft)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($isFocused)
                .onSubmit {
                    chat.ask()
                    isFocused = true
                }
            if chat.conversation.isAnswering {
                button("stop.fill", "Stop", action: chat.stop)
            } else {
                button("arrow.up", "Ask", action: chat.ask).disabled(chat.draft.isEmpty).opacity(chat.draft.isEmpty ? 0.4 : 1)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(height: 34)
        .background(GlassPane(shape: Capsule(), strength: isFocused ? 1.2 : 0.7))
        .onChange(of: chat.focusRequests) { _ in isFocused = true }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 11, weight: .bold)) }
            .buttonStyle(RoundButtonStyle(size: 26, isProminent: true))
            .help(label)
            .accessibilityLabel(label)
    }
}

private struct TurnList: View {
    @ObservedObject var chat: ChatModel
    private static let end = "end"

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(chat.conversation.turns) { turn in
                        TurnView(chat: chat, turn: turn)
                    }
                    Color.clear.frame(height: 1).id(Self.end)
                }
                .padding(.trailing, 10) // clear of the scroll bar
            }
            .onAppear { reader.scrollTo(Self.end, anchor: .bottom) }
            .onChange(of: chat.conversation) { _ in reader.scrollTo(Self.end, anchor: .bottom) }
        }
    }
}

private struct TurnView: View {
    let chat: ChatModel
    let turn: ChatTurn

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turn.question)
                .padding(.horizontal, 11).padding(.vertical, 6)
                .background(GlassPane(shape: RoundedRectangle(cornerRadius: 13, style: .continuous), strength: 0.9))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 60)
            if !turn.answer.isEmpty {
                Text(Self.styled(turn.answer))
                    .lineSpacing(2)
                    .textSelection(.enabled)
                    .tint(.teal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            footer.font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
        }
        .font(.system(size: 12.5))
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var footer: some View {
        switch turn.state {
        case .done: EmptyView()
        case .answering: if turn.answer.isEmpty { ThinkingDots() }
        case .stopped: Text("Stopped")
        case .cutOff: Text("The answer was too long and ends here.")
        case .refused: Text("Claude can't help with this one.")
        case let .failed(problem):
            HStack(spacing: 10) {
                Label(problem.message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                if problem == .badKey {
                    Button("Change Key", action: chat.removeKey).buttonStyle(.plain).foregroundStyle(.white)
                } else if turn.id == chat.conversation.turns.last?.id {
                    Button("Try Again", action: chat.retry).buttonStyle(.plain).foregroundStyle(.white)
                }
            }
        }
    }

    /// Bold, italics, code and links. Line breaks stay as they are.
    private static func styled(_ answer: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: answer, options: options)) ?? AttributedString(answer)
    }
}

/// Three dots taking turns, until the first words arrive.
private struct ThinkingDots: View {
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3) { dot in
                    Circle().frame(width: 6, height: 6)
                        .opacity(isStill ? 0.7 : 0.35 + 0.65 * pow(max(0, sin(time * 5 - Double(dot) * 0.8)), 2))
                }
            }
        }
        .foregroundStyle(.white)
        .frame(height: 14)
        .accessibilityLabel("Claude is thinking")
    }
}

private struct KeyForm: View {
    @ObservedObject var chat: ChatModel
    @State private var key = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 9) {
            Text(chat.keyProblem ?? "Ask Claude quick questions with your own API key.\nAnthropic bills your account for each one.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(chat.keyProblem == nil ? Color.secondary : Color.orange)
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                SecureField("Paste your key (sk-ant-…)", text: $key)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($isFocused)
                    .onSubmit(save)
                Button(action: save) {
                    Text("Save").font(.system(size: 11, weight: .semibold)).foregroundStyle(.black)
                        .padding(.horizontal, 12).frame(height: 24).background(Capsule().fill(.white))
                }
                .buttonStyle(.plain)
                .disabled(key.isEmpty)
                .opacity(key.isEmpty ? 0.4 : 1)
            }
            .padding(.leading, 14)
            .padding(.trailing, 5)
            .frame(width: 340, height: 34)
            .background(GlassPane(shape: Capsule(), strength: isFocused ? 1.2 : 0.7))
            Link("Get a key", destination: URL(string: "https://platform.claude.com/keys/api-keys")!)
                .font(.system(size: 11, weight: .medium)).tint(.teal)
        }
        .onChange(of: chat.focusRequests) { _ in isFocused = true }
    }

    private func save() {
        chat.save(key: key)
        if chat.hasKey {
            key = "" // it has no business staying in memory here
            // The question field takes over once it exists.
            Task { chat.focus() }
        }
    }
}
