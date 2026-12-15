import Testing
import Foundation
@testable import WorklogCore

@Test func weekStartIsMonday() {
    #expect(Day(year: 2026, month: 12, day: 14).weekStart == Day(year: 2026, month: 12, day: 14))
    #expect(Day(year: 2026, month: 12, day: 20).weekStart == Day(year: 2026, month: 12, day: 14))
    #expect(Day(year: 2027, month: 1, day: 3).weekStart == Day(year: 2026, month: 12, day: 28))
}
@Test func addingCrossesMonthAndYear() {
    #expect(Day(year: 2026, month: 12, day: 28).adding(days: 6) == Day(year: 2027, month: 1, day: 3))
    #expect(Day(year: 2026, month: 3, day: 1).adding(days: -1) == Day(year: 2026, month: 2, day: 28))
}
@Test func labels() {
    let d = Day(year: 2026, month: 1, day: 5)
    #expect(d.description == "2026-01-05"); #expect(d.shortLabel == "1/5"); #expect(d.weekdayLabel == "월")
}
@Test func codableRoundTripIsPlainString() throws {
    let data = try JSONEncoder().encode([Day(year: 2026, month: 12, day: 14)])
    #expect(String(decoding: data, as: UTF8.self) == #"["2026-12-14"]"#)
    #expect(try JSONDecoder().decode([Day].self, from: data) == [Day(year: 2026, month: 12, day: 14)])
    #expect(throws: DecodingError.self) { try JSONDecoder().decode([Day].self, from: Data(#"["2026-13-01"]"#.utf8)) }
}
@Test func comparableByDate() { #expect(Day(year: 2026, month: 12, day: 31) < Day(year: 2027, month: 1, day: 1)) }
@Test func parseRejectsInvalid() {
    #expect(Day(string: "2026-02-30") == nil)
    #expect(Day(string: "2026-2-3") == nil)
    #expect(Day(string: "abc") == nil)
    #expect(Day(string: "2026-12-14") == Day(year: 2026, month: 12, day: 14))
}

@Test func monthDayAndLongLabels() {
    let fri = Day(year: 2026, month: 12, day: 18)
    #expect(fri.monthDayLabel == "12월 18일")
    #expect(fri.longLabel == "12월 18일 금요일")
}
@Test func dayLabelHasWeekday() {
    #expect(Day(year: 2026, month: 12, day: 14).dayLabel == "14일 (월)")
    #expect(Day(year: 2027, month: 1, day: 3).dayLabel == "3일 (일)")
}
@Test func yearMonthLabelHasNoDigitGrouping() {
    #expect(Day(year: 2026, month: 12, day: 1).yearMonthLabel == "2026년 12월")
}
@Test func relativeLabelIsTodayOrMonthDay() {
    let fri = Day(year: 2026, month: 12, day: 18)
    #expect(fri.relativeLabel(today: fri) == "오늘")
    #expect(fri.relativeLabel(today: Day(year: 2026, month: 12, day: 17)) == "12월 18일")
}
@Test func weekRangeLabelNamesEndMonthOnlyWhenItChanges() {
    #expect(Day(year: 2026, month: 12, day: 14).weekRangeLabel == "12월 14일 – 20일")
    #expect(Day(year: 2026, month: 12, day: 18).weekRangeLabel == "12월 14일 – 20일")
    #expect(Day(year: 2025, month: 12, day: 29).weekRangeLabel == "12월 29일 – 1월 4일")
    #expect(Day(year: 2026, month: 3, day: 30).weekRangeLabel == "3월 30일 – 4월 5일")
}
@Test func addingMonthsCrossesYear() {
    #expect(Day(year: 2026, month: 12, day: 1).adding(months: 1) == Day(year: 2027, month: 1, day: 1))
    #expect(Day(year: 2027, month: 1, day: 1).adding(months: -1) == Day(year: 2026, month: 12, day: 1))
}

@Suite struct DayRangeTests {
    private func d(_ m: Int, _ dd: Int, y: Int = 2026) -> Day { Day(year: y, month: m, day: dd) }

    @Test func throughIncludesBothEnds() {
        #expect(d(12, 30).through(d(1, 2, y: 2027)) == [d(12, 30), d(12, 31), d(1, 1, y: 2027), d(1, 2, y: 2027)])
        #expect(d(12, 5).through(d(12, 4)).isEmpty)
    }

    @Test func runsMergeConsecutiveDaysAcrossMonths() {
        let runs = dayRuns([d(12, 3), d(11, 30), d(12, 1), d(12, 5), d(12, 2)])
        #expect(runs == [d(11, 30)...d(12, 3), d(12, 5)...d(12, 5)])
    }

    @Test func labels() {
        let today = d(12, 15)
        #expect(datesLabel([today], today: today) == "오늘")
        #expect(datesLabel([d(12, 3)], today: today) == "12월 3일")
        #expect(datesLabel(Set(d(12, 1).through(d(12, 5))), today: today) == "12월 1일 – 5일")
        #expect(datesLabel([d(12, 30), d(12, 31), d(1, 1, y: 2027)], today: today) == "12월 30일 – 1월 1일")
        #expect(datesLabel([d(12, 1), d(12, 3), d(12, 8)], today: today) == "12월 1일 외 2일")
        #expect(shortDatesLabel([d(12, 3), d(12, 1), d(12, 2), d(12, 5)]) == "12/1–12/3, 12/5")
        #expect(compactDaysLabel([d(12, 14)]) == "14일 (월)")
        #expect(compactDaysLabel([d(12, 14), d(12, 15)]) == "14–15일")
        #expect(compactDaysLabel([d(12, 31), d(1, 1, y: 2027)]) == "12/31–1/1")
        #expect(compactDaysLabel([d(12, 14), d(12, 16), d(12, 18)]) == "14일 외 2일")
    }

    @Test func monthGridCoversWholeWeeksMondayFirst() {
        let grid = d(12, 15).monthGrid
        #expect(grid.count % 7 == 0)
        #expect(grid.first == d(11, 30))
        #expect(grid.filter { $0.month == 12 }.count == 31)
        #expect(d(2, 1, y: 2027).monthGrid.count == 28)
    }
}
