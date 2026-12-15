import SwiftUI
import WorklogCore

struct EntryFormView: View {
    let store: WorklogStore
    @Bindable var state: PanelState

    var body: some View {
        let projects = store.pickerProjects(selected: state.draft.projectId)
        let project = projects.first { $0.id == state.draft.projectId } ?? projects.first

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                TextField("제목", text: $state.draft.title, prompt: Text("방금 무엇을 했나요?"))
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit { save(project?.id) }
                Button { save(project?.id) } label: {
                    Image(systemName: "plus").fontWeight(.bold)
                }
                .prominentButton()
                .buttonBorderShape(.circle)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityLabel("저장")
            }
            .padding(.leading, 16)
            .padding([.vertical, .trailing], 5)
            .background(groupFill, in: .capsule)

            bodyField.padding(.top, 6)

            if let message = state.errorMessage {
                Text(message).font(.callout).foregroundStyle(.red).padding(.horizontal, 4).padding(.top, 6)
            }

            EntryChips(store: store, state: state, projectId: $state.draft.projectId,
                       requester: $state.draft.requester, dates: $state.draft.dates, multiple: true)
                .padding(.top, 8)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 14)
    }

    private var bodyField: some View {
        Text(state.draft.body + " ")
            .lineLimit(12)
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .hidden()
            .overlay {
                TextEditor(text: $state.draft.body)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)
                    .accessibilityLabel("내용")
            }
            .overlay(alignment: .topLeading) {
                if state.draft.body.isEmpty {
                    Text("내용 (선택)").foregroundStyle(.tertiary).padding(.leading, 5).allowsHitTesting(false)
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(groupFill, in: .rect(cornerRadius: 14, style: .continuous))
    }

    private func save(_ projectId: UUID?) {
        guard let projectId else { state.errorMessage = "사업을 먼저 추가하세요"; return }
        let d = state.draft
        if state.attempt({
            try store.addEntry(projectId: projectId, title: d.title, body: d.body, requester: d.requester, dates: d.dates)
        }) {
            state.draft.clearAfterSave()
        }
    }
}

struct EntryChips: View {
    let store: WorklogStore
    let state: PanelState
    @Binding var projectId: UUID?
    @Binding var requester: String
    @Binding var dates: Set<Day>
    var multiple = false
    @State private var newProjectName = ""
    @State private var pickingDate = false

    var body: some View {
        let projects = store.pickerProjects(selected: projectId)
        HStack(spacing: 6) {
            projectChip(projects, selected: projects.first { $0.id == projectId } ?? projects.first)
            requesterChip
            dateChip
        }
    }

    private func projectChip(_ projects: [Project], selected: Project?) -> some View {
        chip("folder") {
            if projects.isEmpty {
                TextField("새 사업 이름", text: $newProjectName)
                    .textFieldStyle(.plain)
                    .onSubmit(addProject)
                Button("추가", action: addProject).buttonStyle(.plain).foregroundStyle(.blue)
            } else {
                Menu {
                    Picker("사업", selection: Binding(get: { selected?.id }, set: { projectId = $0 })) {
                        ForEach(projects) { Text($0.name).tag(Optional($0.id)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    Text(selected?.name ?? "").lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.capsule)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .accessibilityLabel("사업")
            }
        }
    }

    private var requesterChip: some View {
        chip("person", maxWidth: 100) {
            TextField("시킨 사람", text: $requester)
                .textFieldStyle(.plain)
        }
    }

    private var dateChip: some View {
        let label = datesLabel(dates)
        return Button { pickingDate = true } label: {
            chip("calendar", maxWidth: nil) { Text(label) }.contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("날짜")
        .accessibilityValue(label)
        .popover(isPresented: $pickingDate) {
            DaysPicker(days: $dates, multiple: multiple) { pickingDate = false }
        }
    }

    private func chip(_ systemImage: String, maxWidth: CGFloat? = .infinity,
                      @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage).foregroundStyle(.secondary)
            content()
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .frame(maxWidth: maxWidth, minHeight: 28, maxHeight: 28, alignment: .leading)
        .background(groupFill, in: .capsule)
    }

    private func addProject() {
        if state.attempt({ projectId = try store.addProject(name: newProjectName).id }) {
            newProjectName = ""
        }
    }
}
