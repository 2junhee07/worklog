import AppKit
import SwiftUI
import WorklogCore

struct WeekView: View {
    let store: WorklogStore
    let state: PanelState
    @State private var weekStart = Day.today().weekStart
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Slide(weekStart) { week in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(week.weekRangeLabel)
                            .font(.title2.bold())
                        Text(week == Day.today().weekStart ? "이번 주" : "월요일부터 일요일까지")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .clipped()
                StepButtons(previous: "이전 주", next: "다음 주") { weekStart = weekStart.adding(days: 7 * $0) }
            }
            .padding(.horizontal, 2)
            .padding(.top, 4)
            Slide(weekStart) { week in
                let groups = weekGroups(weekStart: week, projects: store.projects, entries: store.entries)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(groups, id: \.project.id) { group in
                        HStack(spacing: 6) {
                            Circle().fill(projectColor(group.project.id, in: store.projects)).frame(width: 8, height: 8)
                            Text(group.project.name).lineLimit(1)
                            Spacer()
                            Text("\(group.entries.count)건").fontWeight(.regular)
                        }
                        .sectionHeader()
                        RowGroup {
                            ForEach(group.entries) { EntryRow(store: store, state: state, entry: $0, lead: .weekday) }
                        }
                    }
                    if groups.isEmpty {
                        Text("이 주에는 기록이 없습니다.").emptyNote()
                    } else {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(weekSummaryText(groups), forType: .string)
                            copied = true
                        } label: {
                            Label(copied ? "복사됨" : "사업별 정리 복사", systemImage: "doc.on.doc")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                        .prominentButton()
                        .buttonBorderShape(.capsule)
                        .controlSize(.extraLarge)
                        .padding(.top, 16)
                    }
                }
            }
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}
