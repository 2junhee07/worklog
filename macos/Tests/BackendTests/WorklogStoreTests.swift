import Testing
import Foundation
@testable import WorklogCore

final class TickClock: @unchecked Sendable {
    private var t = 1_800_000_000.0
    private let lock = NSLock()
    func now() -> Date { lock.lock(); defer { lock.unlock() }; t += 1; return Date(timeIntervalSince1970: t) }
}

private func tempDir() -> URL {
    let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    return d
}
private func d(_ day: Int) -> Day { Day(year: 2026, month: 12, day: day) }

@MainActor
@Test func addAndReloadRoundTrip() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json"); let clock = TickClock()
    let s = WorklogStore(fileURL: url, now: { clock.now() })
    let p = try s.addProject(name: "A사업")
    let e = try s.addEntry(projectId: p.id, title: "견적서 작성", body: "거래처 3곳 단가 비교\n최종본 메일 발송",
                           requester: "김부장", date: d(15))
    let r = WorklogStore(fileURL: url)
    #expect(r.projects == [p]); #expect(r.entries == [e]); #expect(r.recoveredBrokenFile == nil)
    #expect(r.entries[0].body == "거래처 3곳 단가 비교\n최종본 메일 발송")
}

@MainActor
@Test func legacyContentFileLoadsAsTitleAndMigratesOnFirstSave() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let legacy = """
    {
      "entries" : [
        {
          "content" : "견적서 작성",
          "createdAt" : "2026-12-15T01:00:00Z",
          "date" : "2026-12-15",
          "id" : "11111111-1111-1111-1111-111111111111",
          "projectId" : "22222222-2222-2222-2222-222222222222",
          "requester" : "김부장"
        },
        {
          "content" : "회의",
          "createdAt" : "2026-12-14T01:00:00Z",
          "date" : "2026-12-14",
          "id" : "33333333-3333-3333-3333-333333333333",
          "projectId" : "22222222-2222-2222-2222-222222222222"
        }
      ],
      "projects" : [
        {
          "createdAt" : "2026-12-01T00:00:00Z",
          "id" : "22222222-2222-2222-2222-222222222222",
          "name" : "A사업"
        }
      ],
      "version" : 1
    }
    """
    try legacy.write(to: url, atomically: true, encoding: .utf8)
    let clock = TickClock()
    let s = WorklogStore(fileURL: url, now: { clock.now() })
    #expect(s.recoveredBrokenFile == nil); #expect(!s.isReadOnly)
    #expect(s.entries.map(\.title) == ["견적서 작성", "회의"])
    #expect(s.entries.map(\.body) == ["", ""])
    #expect(s.entries.map(\.requester) == ["김부장", nil])
    #expect(try String(contentsOf: url, encoding: .utf8) == legacy)

    let (projects, before) = (s.projects, s.entries)
    let added = try s.addEntry(projectId: projects[0].id, title: "새 기록", body: "메모", requester: nil, date: d(16))
    let raw = try String(contentsOf: url, encoding: .utf8)
    #expect(raw.contains("\"title\"") && raw.contains("\"body\"") && !raw.contains("\"content\""))
    let r = WorklogStore(fileURL: url)
    #expect(r.projects == projects); #expect(r.entries == before + [added])
}

@MainActor
@Test func bodyKeepsInnerLinesAndDropsTrailingWhitespace() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    let p = try s.addProject(name: "A")
    let e = try s.addEntry(projectId: p.id, title: "t", body: "  첫 줄\n\n둘째 줄 \n \n", requester: nil, date: d(14))
    #expect(e.body == "  첫 줄\n\n둘째 줄")
    var edited = e; edited.body = " \n\n"
    try s.updateEntry(edited)
    #expect(s.entries[0].body == "")
}

@MainActor
@Test func projectNameValidation() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    #expect(throws: WorklogError.emptyName) { try s.addProject(name: "  ") }
    let a = try s.addProject(name: "A사업")
    #expect(throws: WorklogError.duplicateName) { try s.addProject(name: " A사업 ") }
    try s.renameProject(a.id, to: "A사업")
    let b = try s.addProject(name: "B사업")
    #expect(throws: WorklogError.duplicateName) { try s.renameProject(b.id, to: "A사업") }
    #expect(throws: WorklogError.emptyName) { try s.renameProject(b.id, to: " ") }
}

@MainActor
@Test func entryValidation() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    let p = try s.addProject(name: "A")
    #expect(throws: WorklogError.emptyTitle) { try s.addEntry(projectId: p.id, title: "   ", requester: nil, date: d(14)) }
    #expect(throws: WorklogError.unknownProject) { try s.addEntry(projectId: UUID(), title: "x", requester: nil, date: d(14)) }
    let e = try s.addEntry(projectId: p.id, title: " 회의 ", requester: "  ", date: d(14))
    #expect(e.requester == nil); #expect(e.title == "회의")
    var edited = e; edited.title = "  "
    #expect(throws: WorklogError.emptyTitle) { try s.updateEntry(edited) }
    edited.title = " 수정 "; edited.requester = " 박과장 "
    try s.updateEntry(edited)
    #expect(s.entries.first?.title == "수정"); #expect(s.entries.first?.requester == "박과장")
}

@MainActor
@Test func deleteProjectCascades() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let s = WorklogStore(fileURL: url)
    let a = try s.addProject(name: "A"), b = try s.addProject(name: "B")
    try s.addEntry(projectId: a.id, title: "1", requester: nil, date: d(14))
    try s.addEntry(projectId: a.id, title: "2", requester: nil, date: d(14))
    try s.addEntry(projectId: b.id, title: "3", requester: nil, date: d(14))
    #expect(s.entryCount(inProject: a.id) == 2)
    try s.deleteProject(a.id)
    #expect(s.entries.count == 1)
    #expect(WorklogStore(fileURL: url).entries.count == 1)
}

@MainActor
@Test func brokenFileIsMovedAsideNotOverwritten() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    try "{not json".write(to: url, atomically: true, encoding: .utf8)
    let s = WorklogStore(fileURL: url)
    #expect(s.projects.isEmpty)
    let broken = try #require(s.recoveredBrokenFile)
    #expect(try String(contentsOf: broken, encoding: .utf8) == "{not json")
    #expect(broken.lastPathComponent.hasPrefix("data.json.broken-"))
    try s.addProject(name: "A")
    #expect(WorklogStore(fileURL: url).projects.count == 1)
}

@MainActor
@Test func saveFailureRollsBack() throws {
    let dir = tempDir()
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path); try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
    #expect { try s.addProject(name: "A") } throws: { error in
        guard case .saveFailed = error as? WorklogError else { return false }; return true
    }
    #expect(s.projects.isEmpty)
}

@MainActor
@Test func orderings() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let clock = TickClock()
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"), now: { clock.now() })
    let a = try s.addProject(name: "A"), b = try s.addProject(name: "B"), c = try s.addProject(name: "C")
    try s.addEntry(projectId: a.id, title: "1", requester: "김부장", date: d(14))
    try s.addEntry(projectId: b.id, title: "2", requester: "박과장", date: d(16))
    try s.addEntry(projectId: a.id, title: "3", requester: "김부장", date: d(15))
    #expect(s.entries(inProject: nil).map(\.date) == [d(16), d(15), d(14)])
    #expect(s.entries(inProject: a.id).count == 2)
    #expect(s.projectsByRecentUse.map(\.name) == ["A", "B", "C"])
    try s.addEntry(projectId: b.id, title: "4", requester: nil, date: d(14))
    #expect(s.projectsByRecentUse.map(\.id) == [b.id, a.id, c.id])
    #expect(s.entries(on: d(14)).map(\.title) == ["1", "4"])
    let e = try #require(s.entries.first)
    try s.deleteEntry(e.id)
    #expect(s.entries.count == 3)
}

@MainActor
@Test func brokenFileNeverOverwritesExistingBackup() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let fixed = Date(timeIntervalSince1970: 1_800_000_000)
    try "first".write(to: url, atomically: true, encoding: .utf8)
    let s1 = WorklogStore(fileURL: url, now: { fixed })
    try "second".write(to: url, atomically: true, encoding: .utf8)
    let s2 = WorklogStore(fileURL: url, now: { fixed })
    let b1 = try #require(s1.recoveredBrokenFile), b2 = try #require(s2.recoveredBrokenFile)
    #expect(b1 != b2)
    #expect(try String(contentsOf: b1, encoding: .utf8) == "first")
    #expect(try String(contentsOf: b2, encoding: .utf8) == "second")
}

@MainActor
@Test func failedMoveAsideBlocksWrites() throws {
    let dir = tempDir()
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path); try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    try "{not json".write(to: url, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
    let s = WorklogStore(fileURL: url)
    #expect(s.isReadOnly); #expect(s.recoveredBrokenFile == nil)
    #expect { try s.addProject(name: "A") } throws: { error in
        guard case .saveFailed = error as? WorklogError else { return false }; return true
    }
    #expect(s.projects.isEmpty)
    #expect(try String(contentsOf: url, encoding: .utf8) == "{not json")
}

@MainActor
@Test func updateUnknownEntryThrows() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    let p = try s.addProject(name: "A")
    let e = try s.addEntry(projectId: p.id, title: "x", requester: nil, date: d(14))
    try s.deleteEntry(e.id)
    #expect(throws: WorklogError.unknownEntry) { try s.updateEntry(e) }
}

@MainActor
@Test func projectWithoutStatusLoadsAsActive() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let saved = """
    {
      "entries" : [],
      "projects" : [
        {
          "createdAt" : "2026-12-01T00:00:00Z",
          "id" : "22222222-2222-2222-2222-222222222222",
          "name" : "A사업"
        }
      ],
      "version" : 1
    }
    """
    try saved.write(to: url, atomically: true, encoding: .utf8)
    let s = WorklogStore(fileURL: url)
    #expect(s.recoveredBrokenFile == nil)
    #expect(s.projects.map(\.status) == [.active])
    #expect(try String(contentsOf: url, encoding: .utf8) == saved)
}

@MainActor
@Test func setStatusPersists() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let s = WorklogStore(fileURL: url)
    let a = try s.addProject(name: "A"), b = try s.addProject(name: "B")
    #expect(a.status == .active)
    try s.setStatus(.done, projectId: a.id)
    try s.setStatus(.waiting, projectId: b.id)
    #expect(s.projects.map(\.status) == [.done, .waiting])
    #expect(WorklogStore(fileURL: url).projects.map(\.status) == [.done, .waiting])
}

@MainActor
@Test func setStatusUnknownProjectThrows() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"))
    try s.addProject(name: "A")
    #expect(throws: WorklogError.unknownProject) { try s.setStatus(.done, projectId: UUID()) }
    #expect(s.projects.map(\.status) == [.active])
}

@MainActor
@Test func pickerProjectsHideDoneUnlessSelected() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let clock = TickClock()
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"), now: { clock.now() })
    let a = try s.addProject(name: "A"), b = try s.addProject(name: "B")
    let c = try s.addProject(name: "C"), z = try s.addProject(name: "D")
    try s.addEntry(projectId: a.id, title: "1", requester: nil, date: d(14))
    try s.addEntry(projectId: z.id, title: "2", requester: nil, date: d(14))
    try s.setStatus(.waiting, projectId: b.id)
    try s.setStatus(.done, projectId: c.id)
    #expect(s.pickerProjects(selected: nil).map(\.name) == ["D", "A", "B"])
    #expect(s.pickerProjects(selected: a.id).map(\.name) == ["D", "A", "B"])
    #expect(s.pickerProjects(selected: c.id).map(\.name) == ["D", "A", "B", "C"])
}

@MainActor
@Test func oneEntryHoldsSeveralDays() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json"); let clock = TickClock()
    let s = WorklogStore(fileURL: url, now: { clock.now() })
    let p = try s.addProject(name: "A사업")
    let e = try s.addEntry(projectId: p.id, title: "출장", requester: nil, dates: [d(17), d(15), d(16), d(15)])
    #expect(s.entries.count == 1)
    #expect(e.dates == [d(15), d(16), d(17)])
    #expect(WorklogStore(fileURL: url).entries == [e])
    #expect(s.entries(on: d(16)) == [e])
    #expect(s.entries(on: d(18)).isEmpty)
    #expect(throws: WorklogError.noDates) { try s.addEntry(projectId: p.id, title: "x", requester: nil, dates: []) }
    let json = try String(contentsOf: url, encoding: .utf8)
    #expect(json.contains("\"date\" : \"2026-12-15\""))
}

@MainActor
@Test func editingChangesTheDaysOfTheSameEntry() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json"); let clock = TickClock()
    let s = WorklogStore(fileURL: url, now: { clock.now() })
    let p = try s.addProject(name: "A사업")
    var e = try s.addEntry(projectId: p.id, title: "오류 수정", requester: "박과장", date: d(14))
    e.dates = [d(16), d(14), d(15)]
    try s.updateEntry(e)
    #expect(s.entries.count == 1)
    #expect(WorklogStore(fileURL: url).entries[0].dates == [d(14), d(15), d(16)])
}

@MainActor
@Test func copiesSavedTogetherAreMergedOnLoad() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json")
    let pid = UUID()
    let json = """
    {"version":1,"projects":[{"id":"\(pid)","name":"Office","createdAt":"2026-12-01T00:00:00Z"}],"entries":[
    {"id":"\(UUID())","projectId":"\(pid)","title":"크롤링","body":"내역","date":"2026-12-15","createdAt":"2026-12-15T01:00:00Z"},
    {"id":"\(UUID())","projectId":"\(pid)","title":"크롤링","body":"내역","date":"2026-12-14","createdAt":"2026-12-15T01:00:00Z"},
    {"id":"\(UUID())","projectId":"\(pid)","title":"크롤링","body":"내역","date":"2026-12-16","createdAt":"2026-12-15T02:00:00Z"}]}
    """
    try json.write(to: url, atomically: true, encoding: .utf8)
    let s = WorklogStore(fileURL: url)
    #expect(s.entries.map(\.dates) == [[d(14), d(15)], [d(16)]])
}

@MainActor
@Test func searchMatchesTitleBodyRequesterAndProjectName() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let clock = TickClock()
    let s = WorklogStore(fileURL: dir.appendingPathComponent("data.json"), now: { clock.now() })
    let a = try s.addProject(name: "A사업"), b = try s.addProject(name: "사내 시스템")
    let e1 = try s.addEntry(projectId: a.id, title: "견적서 작성", body: "거래처 3곳 단가 비교", requester: "김부장", date: d(10))
    let e2 = try s.addEntry(projectId: b.id, title: "Server 점검", requester: nil, date: d(14))
    let e3 = try s.addEntry(projectId: a.id, title: "회의", body: "견적 검토", requester: "박과장", date: d(15))
    #expect(s.search("견적") == [e3, e1])
    #expect(s.search("단가") == [e1])
    #expect(s.search("박과장") == [e3])
    #expect(s.search("사내") == [e2])
    #expect(s.search("server") == [e2])
    #expect(s.search("견적 김부장") == [e1])
    #expect(s.search("  ").isEmpty)
    #expect(s.search("없는말").isEmpty)
}

@MainActor
@Test func pinnedEntryPersistsAndOnlyPinnedWriteTheKey() throws {
    let dir = tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("data.json"); let clock = TickClock()
    let s = WorklogStore(fileURL: url, now: { clock.now() })
    let p = try s.addProject(name: "A")
    let a = try s.addEntry(projectId: p.id, title: "계정 정보", requester: nil, date: d(10))
    try s.addEntry(projectId: p.id, title: "회의", requester: nil, date: d(15))
    #expect(!a.pinned)
    try s.setPinned(true, entryId: a.id)
    #expect(WorklogStore(fileURL: url).entries.map(\.pinned) == [true, false])
    let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    #expect((raw["entries"] as! [[String: Any]]).map { $0["pinned"] as? Bool } == [true, nil])
    var edited = s.entries[0]; edited.title = "계정 정보 수정"
    try s.updateEntry(edited)
    #expect(s.entries[0].pinned)
    try s.setPinned(false, entryId: a.id)
    #expect(WorklogStore(fileURL: url).entries.map(\.pinned) == [false, false])
    #expect(throws: WorklogError.unknownEntry) { try s.setPinned(true, entryId: UUID()) }
}
