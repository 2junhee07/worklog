import SwiftUI
import WorklogCore

struct FolderListView: View {
    let store: WorklogStore
    @Bindable var state: PanelState
    @State private var openFolder: Folder?
    @State private var newProjectName = ""
    @State private var renaming: Project?
    @State private var renameText = ""
    @State private var deleting: Project?
    @State private var dragging: UUID?
    @State private var dropTarget: ProjectStatus?

    enum Folder: Hashable { case all, project(UUID) }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if let folder = openFolder {
                folderContent(folder)
            } else {
                searchField
                if state.search.allSatisfy(\.isWhitespace) { folderRows } else { searchResults }
            }
        }
        .alert("이름 변경", isPresented: isPresent($renaming), presenting: renaming) { project in
            TextField("사업 이름", text: $renameText)
            Button("변경") { state.attempt { try store.renameProject(project.id, to: renameText) } }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("‘\(deleting?.name ?? "")’ 사업을 삭제할까요?", isPresented: isPresent($deleting),
                            titleVisibility: .visible, presenting: deleting) { project in
            Button("삭제", role: .destructive) { state.attempt { try store.deleteProject(project.id) } }
        } message: { project in
            Text("기록 \(store.entryCount(inProject: project.id))개도 함께 삭제됩니다")
        }
    }

    @ViewBuilder private var folderRows: some View {
        RowGroup(separatorInset: 44) {
            row("전체", icon: "tray", color: .gray, count: store.entries.count, open: .all)
        }
        ForEach(ProjectStatus.allCases, id: \.self) { status in
            let projects = store.projects.filter { $0.status == status }
            if !projects.isEmpty || dragging != nil {
                VStack(alignment: .leading, spacing: 0) {
                    statusHeader(status, count: projects.count)
                    if !projects.isEmpty && (status != .done || state.doneExpanded) {
                        RowGroup(separatorInset: 44) {
                            ForEach(projects, content: projectRow)
                        }
                        .dropHighlight(dropTarget == status)
                    } else if dragging != nil {
                        RowGroup {
                            Text("여기로 옮기기").foregroundStyle(.tertiary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .dropHighlight(dropTarget == status)
                    }
                }
                .dropDestination(for: String.self) { ids, _ in
                    move(ids.first, to: status)
                } isTargeted: { on in
                    if on { dropTarget = status } else if dropTarget == status { dropTarget = nil }
                }
            }
        }
        RowGroup {
            HStack(spacing: 10) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.blue)
                    .frame(width: 22, height: 22)
                TextField("새 사업", text: $newProjectName, prompt: Text("새 사업").foregroundStyle(.blue))
                    .textFieldStyle(.plain)
                    .onSubmit {
                        if state.attempt({ try store.addProject(name: newProjectName) }) { newProjectName = "" }
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .padding(.top, 14)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("검색", text: $state.search, prompt: Text("검색"))
                .textFieldStyle(.plain)
            if !state.search.isEmpty {
                Button { state.search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(groupFill, in: .capsule)
        .padding(.bottom, 4)
    }

    @ViewBuilder private var searchResults: some View {
        let results = store.search(state.search)
        Text("기록 \(results.count)개").font(.callout).foregroundStyle(.secondary)
            .padding(.horizontal, 4).padding(.top, 8)
        if results.isEmpty {
            Text("찾는 기록이 없습니다.").emptyNote()
        }
        dayGroups(results, lead: .project)
    }

    private func dayGroups(_ entries: [Entry], lead: EntryRow.Lead, pinnable: Bool = false) -> some View {
        ForEach(entries.groupedByDay(), id: \.day) { group in
            Text(group.day.longLabel).sectionHeader()
            RowGroup {
                ForEach(group.entries) { EntryRow(store: store, state: state, entry: $0, lead: lead, pinnable: pinnable) }
            }
        }
    }

    private func projectRow(_ project: Project) -> some View {
        row(project.name, icon: "folder", color: projectColor(project.id, in: store.projects),
            count: store.entryCount(inProject: project.id), open: .project(project.id))
        .draggable(project.id.uuidString) {
            Text(project.name)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 10, style: .continuous))
        }
        .onDragChange { dragging = $0 ? project.id : nil }
        .contextMenu {
            Button("이름 변경") { renameText = project.name; renaming = project }
            statusPicker(project).pickerStyle(.menu)
            Button("삭제", role: .destructive) {
                if store.entryCount(inProject: project.id) == 0 {
                    state.attempt { try store.deleteProject(project.id) }
                } else {
                    deleting = project
                }
            }
        }
    }

    @ViewBuilder private func statusHeader(_ status: ProjectStatus, count: Int) -> some View {
        let label = HStack(spacing: 4) {
            Text(status.label)
            Text("\(count)").monospacedDigit().foregroundStyle(.tertiary)
            if status == .done {
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .rotationEffect(.degrees(state.doneExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
        }
        .sectionHeader()
        if status == .done {
            Button { state.doneExpanded.toggle() } label: { label.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityValue(state.doneExpanded ? "펼침" : "접힘")
        } else {
            label
        }
    }

    private func statusPicker(_ project: Project) -> some View {
        Picker("상태", selection: Binding(get: { project.status }, set: { status in
            state.attempt { try store.setStatus(status, projectId: project.id) }
        })) {
            ForEach(ProjectStatus.allCases, id: \.self) { Text($0.label).tag($0) }
        }
    }

    private func statusMenu(_ project: Project) -> some View {
        Menu {
            statusPicker(project).pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 3) {
                Text(project.status.label)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .semibold))
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(groupFill, in: .capsule)
            .contentShape(.capsule)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("상태")
        .accessibilityValue(project.status.label)
    }

    @ViewBuilder private func folderContent(_ folder: Folder) -> some View {
        let projectId: UUID? = if case .project(let id) = folder { id } else { nil }
        let project = store.projects.first { $0.id == projectId }
        let entries = store.entries(inProject: projectId)

        Button { openFolder = nil } label: {
            HStack(spacing: 2) {
                Image(systemName: "chevron.left").fontWeight(.semibold)
                Text("사업")
            }
            .foregroundStyle(.blue)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
        .padding(.bottom, 6)
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) {
                Text(projectId == nil ? "전체" : project?.name ?? "").font(.title2.bold())
                if let project { statusMenu(project) }
            }
            Text("기록 \(entries.count)개").font(.callout).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 2)
        .padding(.top, 4)
        if entries.isEmpty {
            Text("위 입력칸에 첫 기록을 남겨보세요.").emptyNote()
        }
        if projectId == nil {
            dayGroups(entries, lead: .project)
        } else {
            let pinned = entries.filter(\.pinned)
            if !pinned.isEmpty {
                Text("고정됨").sectionHeader()
                RowGroup {
                    ForEach(pinned) { EntryRow(store: store, state: state, entry: $0, pinnable: true) }
                }
            }
            dayGroups(entries.filter { !$0.pinned }, lead: .none, pinnable: true)
        }
    }

    private func row(_ title: String, icon: String, color: Color, count: Int, open: Folder) -> some View {
        let action = {
            openFolder = open
            if case .project(let id) = open { state.draft.projectId = id }
        }
        return HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(color, in: .rect(cornerRadius: 7, style: .continuous))
            Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            Text("\(count)").monospacedDigit().foregroundStyle(.secondary)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }

    private func move(_ raw: String?, to status: ProjectStatus) -> Bool {
        dragging = nil
        dropTarget = nil
        guard let id = raw.flatMap(UUID.init(uuidString:)),
              store.projects.contains(where: { $0.id == id && $0.status != status }) else { return false }
        return state.attempt { try store.setStatus(status, projectId: id) }
    }

    private func isPresent(_ item: Binding<Project?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}

private extension View {
    func dropHighlight(_ on: Bool) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.blue, lineWidth: 2)
                .background(.blue.opacity(0.12), in: .rect(cornerRadius: 16, style: .continuous))
                .opacity(on ? 1 : 0)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder func onDragChange(_ change: @escaping (Bool) -> Void) -> some View {
        if #available(macOS 26, *) {
            onDragSessionUpdated { session in
                switch session.phase {
                case .initial, .active: change(true)
                default: change(false)
                }
            }
        } else {
            self
        }
    }
}

private extension ProjectStatus {
    var label: String {
        switch self {
        case .active: "진행중"
        case .waiting: "대기"
        case .done: "종료"
        }
    }
}
