import SwiftUI
import WorklogCore

struct EntryRow: View {
    enum Lead { case none, project, weekday }

    let store: WorklogStore
    let state: PanelState
    let entry: Entry
    var lead = Lead.none
    var pinnable = false

    var body: some View {
        Button { state.memo = entry } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                switch lead {
                case .none: EmptyView()
                case .project:
                    Circle().fill(projectColor(entry.projectId, in: store.projects)).frame(width: 8, height: 8)
                case .weekday:
                    Text(compactDaysLabel(entry.dates))
                        .font(.callout).monospacedDigit().foregroundStyle(.secondary)
                        .frame(minWidth: 46, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                    if entry.dates.count > 1 && lead != .weekday {
                        Text(datesLabel(Set(entry.dates))).font(.caption).foregroundStyle(.secondary)
                    }
                    if let first = entry.bodyLines.first {
                        Text(first).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let requester = entry.requester {
                    Text(requester).font(.callout).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if pinnable {
                Button(entry.pinned ? "고정 해제" : "상단 고정") {
                    state.attempt { try store.setPinned(!entry.pinned, entryId: entry.id) }
                }
            }
            Button("삭제", role: .destructive) { state.attempt { try store.deleteEntry(entry.id) } }
        }
    }
}
