import SwiftUI

/// Commits every mounted text field's draft, so Save, Export, Reload and Close act on
/// what is on screen rather than on the last keystroke that happened to be applied.
final class FieldEditCoordinator {
    static let shared = FieldEditCoordinator()

    private var commits: [UUID: () -> Void] = [:]

    func register(_ commit: @escaping () -> Void) -> UUID {
        let token = UUID()
        commits[token] = commit
        return token
    }

    func unregister(_ token: UUID) {
        commits.removeValue(forKey: token)
    }

    func commitAll() {
        for commit in commits.values {
            commit()
        }
    }
}

/// The draft state behind a commit-on-blur field.
///
/// The field edits `draft`; the model only sees `text`, once per editing session. That
/// keeps undo at one step per edit instead of one per keystroke, and keeps the preview
/// from re-rendering on every letter.
struct FieldDraft: Equatable {
    private(set) var text: String
    private(set) var draft: String

    init(text: String) {
        self.text = text
        self.draft = text
    }

    /// Focus arrived: start from whatever the model holds now.
    mutating func beginEditing() {
        draft = text
    }

    mutating func edit(_ value: String) {
        draft = value
    }

    /// The value the model should take, or nil when the draft matches it already.
    mutating func commit() -> String? {
        guard draft != text else { return nil }
        text = draft
        return text
    }

    /// The model changed underneath the field: undo, reload, or another binding.
    mutating func syncFromModel(_ value: String) {
        text = value
        if draft != value {
            draft = value
        }
    }
}

/// A text field that writes to the model when it loses focus (or on Return), not on
/// every keystroke.
struct CommitOnBlurTextField: View {
    private let label: String?
    private let prompt: String?
    @Binding private var text: String
    @State private var state: FieldDraft
    @FocusState private var focused: Bool
    @State private var token: UUID?

    init(_ prompt: String, text: Binding<String>) {
        self.label = nil
        self.prompt = prompt
        _text = text
        _state = State(initialValue: FieldDraft(text: text.wrappedValue))
    }

    /// The labelled form, matching `TextField(text:prompt:label:)`.
    init(label: String, prompt: String, text: Binding<String>) {
        self.label = label
        self.prompt = prompt
        _text = text
        _state = State(initialValue: FieldDraft(text: text.wrappedValue))
    }

    var body: some View {
        field
            .focused($focused)
            .onSubmit { commit() }
            .onChange(of: focused) { _, isFocused in
                if isFocused {
                    state.beginEditing()
                } else {
                    commit()
                }
            }
            .onChange(of: text) { _, newValue in
                if !focused {
                    state.syncFromModel(newValue)
                }
            }
            .onAppear { token = FieldEditCoordinator.shared.register(commit) }
            .onDisappear {
                commit()
                if let token { FieldEditCoordinator.shared.unregister(token) }
                token = nil
            }
    }

    @ViewBuilder private var field: some View {
        if let label {
            TextField(text: draftBinding, prompt: prompt.map { Text($0) }) { Text(label) }
        } else if let prompt {
            TextField(prompt, text: draftBinding)
        } else {
            TextField("", text: draftBinding)
        }
    }

    private var draftBinding: Binding<String> {
        Binding(get: { state.draft }, set: { state.edit($0) })
    }

    private func commit() {
        if let value = state.commit() {
            text = value
        }
    }
}

/// The multi-line version, for the blurb, quote and bio.
struct CommitOnBlurTextEditor: View {
    @Binding private var text: String
    @State private var state: FieldDraft
    @FocusState private var focused: Bool
    @State private var token: UUID?

    init(text: Binding<String>) {
        _text = text
        _state = State(initialValue: FieldDraft(text: text.wrappedValue))
    }

    var body: some View {
        TextEditor(text: draftBinding)
            .focused($focused)
            .onChange(of: focused) { _, isFocused in
                if isFocused {
                    state.beginEditing()
                } else {
                    commit()
                }
            }
            .onChange(of: text) { _, newValue in
                if !focused {
                    state.syncFromModel(newValue)
                }
            }
            .onAppear { token = FieldEditCoordinator.shared.register(commit) }
            .onDisappear {
                commit()
                if let token { FieldEditCoordinator.shared.unregister(token) }
                token = nil
            }
    }

    private var draftBinding: Binding<String> {
        Binding(get: { state.draft }, set: { state.edit($0) })
    }

    private func commit() {
        if let value = state.commit() {
            text = value
        }
    }
}
