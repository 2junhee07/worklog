import SwiftUI
import WorklogCore

struct DaysPicker: View {
    enum Mode: Comparable { case single, several, range }

    @Binding var days: Set<Day>
    let multiple: Bool
    let done: () -> Void
    @State private var month: Day
    @State private var mode: Mode
    @State private var rangeStart: Day?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(days: Binding<Set<Day>>, multiple: Bool, done: @escaping () -> Void) {
        _days = days
        self.multiple = multiple
        self.done = done
        let picked = days.wrappedValue
        let shown = picked.max() ?? .today()
        _month = State(initialValue: Day(year: shown.year, month: shown.month, day: 1))
        _mode = State(initialValue: picked.count <= 1 ? .single : dayRuns(picked).count == 1 ? .range : .several)
    }

    var body: some View {
        let today = Day.today()
        VStack(alignment: .leading, spacing: 10) {
            if multiple {
                SlidingTabs(selection: $mode, options: [(.single, "하루"), (.several, "여러 날"), (.range, "기간")],
                            label: "고르는 방식")
                    .onChange(of: mode) { rangeStart = nil }
            }
            HStack {
                Slide(month) { Text($0.yearMonthLabel).font(.headline).frame(maxWidth: .infinity, alignment: .leading) }
                    .clipped()
                StepButtons(previous: "이전 달", next: "다음 달") { month = month.adding(months: $0) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 2), count: 7), spacing: 2) {
                ForEach(["월", "화", "수", "목", "금", "토", "일"], id: \.self) {
                    Text($0).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                }
            }
            Slide(month) { shown in
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 2), count: 7), spacing: 2) {
                    ForEach(shown.monthGrid, id: \.self) { day in
                        if day.month == shown.month {
                            dayButton(day, isToday: day == today)
                        } else {
                            Color.clear.frame(height: 30)
                        }
                    }
                }
            }
            .frame(height: 6 * 32, alignment: .top)
            .clipped()
            if multiple {
                HStack {
                    Slide(mode) { _ in Text(hint).font(.caption).foregroundStyle(.secondary) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .clipped()
                    Button("완료", action: done)
                        .prominentButton()
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .keyboardShortcut(.defaultAction)
                        .opacity(mode == .single ? 0 : 1)
                        .disabled(mode == .single)
                        .animation(reduceMotion ? nil : .glide, value: mode)
                }
            }
        }
        .padding(12)
        .frame(width: 7 * 30 + 6 * 2 + 24)
    }

    private var hint: String {
        switch mode {
        case .single: "누르면 바로 닫힙니다."
        case .several: "누를 때마다 더하거나 뺍니다."
        case .range: rangeStart == nil ? "시작일을 누르세요." : "끝나는 날을 누르세요."
        }
    }

    private func dayButton(_ day: Day, isToday: Bool) -> some View {
        let on = days.contains(day)
        return Button { pick(day) } label: {
            Text("\(day.day)")
                .monospacedDigit()
                .fontWeight(isToday ? .semibold : .regular)
                .foregroundStyle(on ? Color.white : isToday ? Color.red : Color.primary)
                .frame(width: 30, height: 30)
                .background(on ? Color.accentColor : Color.clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.longLabel)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(_ day: Day) {
        withAnimation(reduceMotion ? nil : .glide) { apply(day) }
    }

    private func apply(_ day: Day) {
        switch mode {
        case .single:
            days = [day]
            done()
        case .several:
            if !days.contains(day) { days.insert(day) } else if days.count > 1 { days.remove(day) }
        case .range:
            if let start = rangeStart {
                days = Set(min(start, day).through(max(start, day)))
                rangeStart = nil
            } else {
                days = [day]
                rangeStart = day
            }
        }
    }
}
