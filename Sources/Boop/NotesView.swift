import BoopCore
import SwiftUI

/// The notes on the left, the one being written on the right.
struct NotesView: View {
    @ObservedObject var notes: NotesModel
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                VStack(spacing: 4) {
                    Button(action: notes.add) {
                        Label("New note", systemImage: "square.and.pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8).frame(height: 24).contentShape(Rectangle())
                    }
                    .help("New note (Command-N)")
                    if notes.book.notes.count > 3 || !notes.search.isEmpty {
                        TextField("Search", text: $notes.search).textFieldStyle(.plain).font(.system(size: 12))
                            .padding(.horizontal, 8).frame(height: 22)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.white.opacity(0.08)))
                    }
                    list
                }
                .buttonStyle(.plain)
                .frame(width: 142)
                editor
            }
            if let problem = notes.problem {
                Text(problem).font(.system(size: 11)).foregroundStyle(.orange).lineLimit(1).help(problem)
            }
        }
        .onChange(of: notes.focusRequests) { _ in isFocused = true }
    }

    private var list: some View {
        ScrollViewReader { scroller in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(notes.found) { note in
                        let isSelected = note.id == notes.book.selected
                        Button { notes.select(note.id) } label: {
                            Text(note.title).font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? Color.white : Color.secondary)
                                .lineLimit(1).truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 8).frame(height: 24)
                                .background { if isSelected { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.white.opacity(0.14)) } }
                                .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .onChange(of: notes.book.selected) { scroller.scrollTo($0) }
        }
    }

    private var editor: some View {
        TextEditor(text: Binding(get: { notes.book.current.text }, set: notes.write))
            .font(.system(size: 13))
            .scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .focused($isFocused)
            .accessibilityLabel("Note")
            .overlay(alignment: .topLeading) {
                if notes.book.current.text.isEmpty {
                    // As far in as the text itself starts.
                    Text("Write something down").font(.system(size: 13)).foregroundStyle(.secondary).padding(.leading, 5).allowsHitTesting(false)
                }
            }
            .padding(EdgeInsets(top: 9, leading: 7, bottom: 6, trailing: 34))
            .overlay(alignment: .topTrailing) {
                VStack(spacing: 2) {
                    if !notes.book.current.isBlank { tool("trash", "Delete this note", notes.removeCurrent) }
                    if notes.book.removed != nil { tool("arrow.uturn.backward", "Bring back the deleted note", notes.restore) }
                }
                .padding(6)
            }
            .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: isFocused ? 0.9 : 0.6))
    }

    private func tool(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium)).frame(width: 24, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(label)
        .accessibilityLabel(label)
    }
}
