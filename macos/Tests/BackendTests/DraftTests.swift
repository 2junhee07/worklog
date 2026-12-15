import Testing
import Foundation
@testable import WorklogCore

@Suite struct DraftTests {
    @Test func clearAfterSaveKeepsProjectAndDate() {
        let id = UUID()
        var d = Draft(date: Day(year: 2026, month: 12, day: 14))
        d.title = "x"; d.body = "y"; d.projectId = id; d.requester = "kim"
        d.clearAfterSave()
        #expect(d.title == "" && d.body == "" && d.requester == "" && d.projectId == id)
        #expect(d.dates == [Day(year: 2026, month: 12, day: 14)])
    }

    @Test func resetForRevealChangesOnlyDate() {
        let id = UUID()
        var d = Draft(date: Day(year: 2026, month: 12, day: 1))
        d.title = "x"; d.body = "y"; d.projectId = id; d.requester = "kim"
        d.resetForReveal(today: Day(year: 2026, month: 12, day: 14))
        #expect(d.dates == [Day(year: 2026, month: 12, day: 14)])
        #expect(d.title == "x" && d.body == "y" && d.projectId == id && d.requester == "kim")
    }
}
