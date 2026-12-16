import SwiftUI
import WorklogCore

struct MemoPage: View {
    let store: WorklogStore
    let state: PanelState
    let original: Entry
    @State private var entry: Entry
    @State private var dates: Set<Day>
    @State private var confirmingDelete = false
    @State private var confirmingDiscard = false
    @FocusState private var bodyFocused: Bool

    init(store: WorklogStore, state: PanelState, entry: Entry) {
        self.store = store
        self.state = state
        original = entry
        _entry = State(initialValue: entry)
        _dates = State(initialValue: Set(entry.dates))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(action: back) {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left").fontWeight(.semibold)
                        Text("뒤로")
                    }
                    .foregroundStyle(.blue)
                    .contentShape(Rectangle())
                }
                Spacer()
                Button(action: togglePin) {
                    Text(entry.pinned ? "고정 해제" : "상단 고정").foregroundStyle(.blue).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            .padding(.bottom, 10)

            TextField("제목", text: $entry.title, prompt: Text("제목"))
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .semibold))
                .padding(.horizontal, 2)
                .padding(.bottom, 10)

            TextEditor(text: $entry.body)
                .font(.system(size: 14))
                .scrollContentBackground(.hidden)
                .focused($bodyFocused)
                .accessibilityLabel("내용")
                .overlay(alignment: .topLeading) {
                    if entry.body.isEmpty {
                        Text("내용").font(.system(size: 14)).foregroundStyle(.tertiary)
                            .padding(.leading, 5).allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 10)
                .frame(maxHeight: .infinity)
                .groupBackground()

            EntryChips(store: store, state: state,
                       projectId: Binding(get: { entry.projectId }, set: { if let id = $0 { entry.projectId = id } }),
                       requester: Binding(get: { entry.requester ?? "" }, set: { entry.requester = $0 }),
                       dates: $dates, multiple: true)
                .padding(.top, 10)

            if let message = state.errorMessage {
                Text(message).font(.callout).foregroundStyle(.red).padding(.horizontal, 4).padding(.top, 8)
            }

            HStack {
                Button("삭제", role: .destructive) { confirmingDelete = true }
                    .foregroundStyle(.red)
                Spacer()
                Button(action: save) { Text("저장").fontWeight(.semibold).padding(.horizontal, 8) }
                    .prominentButton()
                    .buttonBorderShape(.capsule)
                    .keyboardShortcut(.return, modifiers: .command)
            }
            .controlSize(.large)
            .padding(.top, 12)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { bodyFocused = true }
        .onKeyPress(.escape) { back(); return .handled }
        .onExitCommand(perform: back)
        .confirmationDialog("이 기록을 삭제할까요?", isPresented: $confirmingDelete) {
            Button("삭제", role: .destructive) {
                if state.attempt({ try store.deleteEntry(entry.id) }) { state.memo = nil }
            }
        }
        .confirmationDialog("변경 사항을 저장할까요?", isPresented: $confirmingDiscard) {
            Button("저장", action: save)
            Button("버리기", role: .destructive) { state.memo = nil }
        }
    }

    private func back() {
        var unchanged = original
        unchanged.pinned = entry.pinned
        if entry == unchanged && dates == Set(original.dates) { state.memo = nil } else { confirmingDiscard = true }
    }

    private func togglePin() {
        if state.attempt({ try store.setPinned(!entry.pinned, entryId: entry.id) }) { entry.pinned.toggle() }
    }

    private func save() {
        var edited = entry
        edited.dates = dates.sorted()
        if state.attempt({ try store.updateEntry(edited) }) { state.memo = nil }
    }
}
