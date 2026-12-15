import SwiftUI
import WorklogCore

struct CalendarView: View {
    let store: WorklogStore
    let state: PanelState
    @State private var month = Day(year: Day.today().year, month: Day.today().month, day: 1)
    @State private var selected = Day.today()
    @Namespace private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let byDay = entriesByDay()
        let today = Day.today()
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Slide(month) {
                    Text($0.yearMonthLabel)
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .clipped()
                StepButtons(previous: "이전 달", next: "다음 달") { month = month.adding(months: $0) }
            }
            .padding(.horizontal, 2)
            .padding(.top, 4)
            .padding(.bottom, 10)
            Slide(month) { shown in
                VStack(alignment: .leading, spacing: 0) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                        ForEach(["월", "화", "수", "목", "금", "토", "일"], id: \.self) {
                            Text($0).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                                .padding(.top, 4).padding(.bottom, 6)
                        }
                        ForEach(shown.monthGrid, id: \.self) { day in
                            if day.month == shown.month {
                                cell(day, entries: byDay[day] ?? [], isToday: day == today)
                            } else {
                                Color.clear.frame(height: 40)
                            }
                        }
                    }
                    .background {
                        if selected.year == shown.year && selected.month == shown.month {
                            Circle().fill(Color.primary)
                                .matchedGeometryEffect(id: selected, in: grid, isSource: false)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .groupBackground()
                    Slide(selected) { day in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(day.longLabel).sectionHeader()
                            let entries = store.entries(on: day)
                            if entries.isEmpty {
                                Text("이날은 기록이 없습니다.").emptyNote()
                            } else {
                                RowGroup {
                                    ForEach(entries) { EntryRow(store: store, state: state, entry: $0, lead: .project) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func entriesByDay() -> [Day: [Entry]] {
        var byDay: [Day: [Entry]] = [:]
        for e in store.entries { for d in e.dates { byDay[d, default: []].append(e) } }
        return byDay
    }

    private func cell(_ day: Day, entries: [Entry], isToday: Bool) -> some View {
        let isSelected = day == selected
        return Button { withAnimation(reduceMotion ? nil : .glide) { selected = day } } label: {
            VStack(spacing: 2) {
                Text("\(day.day)")
                    .fontWeight(isToday ? .semibold : .regular)
                    .monospacedDigit()
                    .foregroundStyle(isToday ? Color.white
                                     : isSelected ? Color(nsColor: .textBackgroundColor) : Color.primary)
                    .frame(width: 26, height: 26)
                    .background(isToday ? Color.red : Color.clear, in: .circle)
                    .matchedGeometryEffect(id: day, in: grid)
                HStack(spacing: 2) {
                    ForEach(entries.prefix(3)) {
                        Circle().fill(projectColor($0.projectId, in: store.projects)).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(day.monthDayLabel) 기록 \(entries.count)개")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
