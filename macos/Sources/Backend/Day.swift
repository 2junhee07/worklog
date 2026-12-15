import Foundation

extension Calendar {
    public static var worklog: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = .current
        return c
    }
}

public struct Day: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int, month: Int, day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year; self.month = month; self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .worklog) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public init?(string: String) {
        let p = string.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2,
              let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2]) else { return nil }
        let day = Day(year: y, month: m, day: d)
        guard Day(day.date()) == day else { return nil }
        self = day
    }

    public static func today(calendar: Calendar = .worklog) -> Day { Day(Date(), calendar: calendar) }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    public var shortLabel: String { "\(month)/\(day)" }
    public var weekdayLabel: String {
        let c = Calendar.worklog
        return ["일", "월", "화", "수", "목", "금", "토"][c.component(.weekday, from: date(calendar: c)) - 1]
    }
    public var monthDayLabel: String { "\(month)월 \(day)일" }
    public var longLabel: String { "\(monthDayLabel) \(weekdayLabel)요일" }
    public var dayLabel: String { "\(day)일 (\(weekdayLabel))" }
    public var yearMonthLabel: String { "\(year)년 \(month)월" }
    public func relativeLabel(today: Day = .today()) -> String { self == today ? "오늘" : monthDayLabel }
    public var weekRangeLabel: String {
        let start = weekStart, end = start.adding(days: 6)
        return "\(start.monthDayLabel) – \(end.month == start.month ? "" : "\(end.month)월 ")\(end.day)일"
    }

    public func adding(days: Int) -> Day { adding(days, .day) }
    public func adding(months: Int) -> Day { adding(months, .month) }

    private func adding(_ value: Int, _ unit: Calendar.Component) -> Day {
        let c = Calendar.worklog
        return Day(c.date(byAdding: unit, value: value, to: date(calendar: c))!, calendar: c)
    }

    public var monthGrid: [Day] {
        var days: [Day] = []
        var d = Day(year: year, month: month, day: 1).weekStart
        repeat {
            for _ in 0..<7 { days.append(d); d = d.adding(days: 1) }
        } while d.month == month
        return days
    }

    public func through(_ end: Day) -> [Day] {
        var days: [Day] = [], d = self
        while d <= end { days.append(d); d = d.adding(days: 1) }
        return days
    }

    public var weekStart: Day {
        let c = Calendar.worklog
        let wd = c.component(.weekday, from: date(calendar: c))
        return adding(days: -((wd + 5) % 7))
    }

    public func date(calendar: Calendar = .worklog) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let d = Day(string: s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid day: \(s)"))
        }
        self = d
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

public func dayRuns(_ days: some Sequence<Day>) -> [ClosedRange<Day>] {
    var runs: [ClosedRange<Day>] = []
    for d in Set(days).sorted() {
        if let last = runs.last, last.upperBound.adding(days: 1) == d {
            runs[runs.count - 1] = last.lowerBound...d
        } else {
            runs.append(d...d)
        }
    }
    return runs
}

public func datesLabel(_ days: Set<Day>, today: Day = .today()) -> String {
    let runs = dayRuns(days)
    guard let first = runs.first else { return "" }
    let (a, b) = (first.lowerBound, first.upperBound)
    if runs.count > 1 { return "\(a.monthDayLabel) 외 \(days.count - 1)일" }
    if a == b { return a.relativeLabel(today: today) }
    return "\(a.monthDayLabel) – \(b.month == a.month ? "" : "\(b.month)월 ")\(b.day)일"
}

public func shortDatesLabel(_ days: some Sequence<Day>) -> String {
    dayRuns(days).map {
        $0.lowerBound == $0.upperBound ? $0.lowerBound.shortLabel : "\($0.lowerBound.shortLabel)–\($0.upperBound.shortLabel)"
    }.joined(separator: ", ")
}

public func compactDaysLabel(_ days: [Day]) -> String {
    let runs = dayRuns(days)
    guard let first = runs.first else { return "" }
    let (a, b) = (first.lowerBound, first.upperBound)
    if runs.count > 1 { return "\(a.day)일 외 \(Set(days).count - 1)일" }
    if a == b { return a.dayLabel }
    return a.month == b.month ? "\(a.day)–\(b.day)일" : "\(a.shortLabel)–\(b.shortLabel)"
}
