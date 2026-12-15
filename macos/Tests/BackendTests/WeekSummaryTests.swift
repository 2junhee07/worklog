import Testing
import Foundation
@testable import WorklogCore

private func p(_ n: String) -> Project { Project(id: UUID(), name: n, createdAt: Date(timeIntervalSince1970: 0)) }
private func e(_ pr: Project, _ c: String, _ r: String?, _ day: Day, _ t: Double = 0) -> Entry {
    Entry(id: UUID(), projectId: pr.id, title: c, requester: r, date: day, createdAt: Date(timeIntervalSince1970: t))
}
private func d(_ m: Int, _ dd: Int, y: Int = 2026) -> Day { Day(year: y, month: m, day: dd) }

@Test func summaryTextMatchesSpec() {
    let a = p("A사업"), b = p("B사업"), c = p("C사업")
    let es = [e(a, "미팅자료 준비", "박과장", d(12, 17)), e(c, "지난주", nil, d(12, 8)),
              e(b, "계약서 검토", "김부장", d(12, 16)), e(a, "견적서 작성", "김부장", d(12, 15))]
    let text = weekSummaryText(weekGroups(weekStart: d(12, 14), projects: [a, b, c], entries: es))
    #expect(text == "[A사업]\n- 12/15 견적서 작성 (김부장)\n- 12/17 미팅자료 준비 (박과장)\n\n[B사업]\n- 12/16 계약서 검토 (김부장)")
}

@Test func noRequesterOmitsParens() {
    let a = p("A")
    let text = weekSummaryText(weekGroups(weekStart: d(12, 14), projects: [a], entries: [e(a, "권한 설정 변경", nil, d(12, 16))]))
    #expect(text == "[A]\n- 12/16 권한 설정 변경")
}

@Test func bodyLinesFollowTheirEntryIndentedSkippingBlanks() {
    let a = p("A사업")
    var x = e(a, "견적서 작성", "김부장", d(12, 15))
    x.body = "  거래처 3곳 단가 비교 \n\n   \n최종본 메일 발송\t"
    let text = weekSummaryText(weekGroups(weekStart: d(12, 14), projects: [a], entries: [x, e(a, "회의", nil, d(12, 16))]))
    #expect(text == "[A사업]\n- 12/15 견적서 작성 (김부장)\n  거래처 3곳 단가 비교\n  최종본 메일 발송\n- 12/16 회의")
}

@Test func sameDayOrderedByCreatedAt() {
    let a = p("A")
    let es = [e(a, "둘째", nil, d(12, 15), 2), e(a, "첫째", nil, d(12, 15), 1)]
    #expect(weekGroups(weekStart: d(12, 14), projects: [a], entries: es)[0].entries.map(\.title) == ["첫째", "둘째"])
}

@Test func sundayBelongsToSameWeek() {
    let a = p("A"), x = e(a, "일요일", nil, d(12, 20))
    #expect(weekGroups(weekStart: d(12, 14), projects: [a], entries: [x]).count == 1)
    #expect(weekGroups(weekStart: d(12, 21), projects: [a], entries: [x]).isEmpty)
}

@Test func yearBoundaryWeek() {
    let a = p("A")
    let es = [e(a, "in", nil, d(1, 3, y: 2027)), e(a, "out", nil, d(1, 4, y: 2027))]
    #expect(weekGroups(weekStart: d(12, 28), projects: [a], entries: es)[0].entries.map(\.title) == ["in"])
}

@Test func emptyWeekIsEmptyString() {
    #expect(weekSummaryText([]) == "")
}

@Test func groupedByDayNewestDateFirstKeepingOrderWithinADay() {
    let a = p("A")
    let es = [e(a, "16-1", nil, d(12, 16)), e(a, "14", nil, d(12, 14)), e(a, "16-2", nil, d(12, 16)), e(a, "15", nil, d(12, 15))]
    let groups = es.groupedByDay()
    #expect(groups.map(\.day) == [d(12, 16), d(12, 15), d(12, 14)])
    #expect(groups[0].entries.map(\.title) == ["16-1", "16-2"])
    #expect([Entry]().groupedByDay().isEmpty)
}

@Test func severalDaysShowOnOneLine() {
    let a = p("A")
    var x = Entry(id: UUID(), projectId: a.id, title: "출장", requester: "김부장", dates: [d(12, 15), d(12, 16), d(12, 18)],
                  createdAt: Date(timeIntervalSince1970: 5))
    x.body = "현장 점검"
    let other = e(a, "회의", nil, d(12, 17))
    let groups = weekGroups(weekStart: d(12, 14), projects: [a], entries: [other, x])
    #expect(weekSummaryText(groups) == "[A]\n- 12/15–12/16, 12/18 출장 (김부장)\n  현장 점검\n- 12/17 회의")
}

@Test func rangeStartingLastWeekStillShowsThisWeek() {
    let a = p("A")
    let x = Entry(id: UUID(), projectId: a.id, title: "점검", requester: nil, dates: d(12, 11).through(d(12, 15)),
                  createdAt: Date(timeIntervalSince1970: 0))
    #expect(weekSummaryText(weekGroups(weekStart: d(12, 14), projects: [a], entries: [x])) == "[A]\n- 12/11–12/15 점검")
}
