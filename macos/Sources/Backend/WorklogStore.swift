import Foundation
import Observation

@MainActor @Observable
public final class WorklogStore {
    public private(set) var projects: [Project] = []
    public private(set) var entries: [Entry] = []
    public private(set) var recoveredBrokenFile: URL?
    public private(set) var isReadOnly = false

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let now: @Sendable () -> Date

    public init(fileURL: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.fileURL = fileURL
        self.now = now
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let file = try Self.decoder.decode(WorklogFile.self, from: Data(contentsOf: fileURL))
            projects = file.projects.sorted { $0.createdAt < $1.createdAt }
            entries = mergedBatches(file.entries)
        } catch {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd-HHmmss"
            let base = fileURL.deletingLastPathComponent()
                .appendingPathComponent(fileURL.lastPathComponent + ".broken-" + f.string(from: now()))
            var dest = base, n = 0
            while FileManager.default.fileExists(atPath: dest.path) { n += 1; dest = URL(fileURLWithPath: base.path + "-\(n)") }
            do { try FileManager.default.moveItem(at: fileURL, to: dest); recoveredBrokenFile = dest }
            catch { isReadOnly = true }
        }
    }

    public static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("업무관리", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("data.json")
    }

    @discardableResult
    public func addProject(name: String) throws -> Project {
        let name = try validName(name, excluding: nil)
        let p = Project(id: UUID(), name: name, createdAt: now())
        try mutate { projects.append(p) }
        return p
    }

    public func renameProject(_ id: UUID, to name: String) throws {
        guard let i = projects.firstIndex(where: { $0.id == id }) else { throw WorklogError.unknownProject }
        let name = try validName(name, excluding: id)
        try mutate { projects[i].name = name }
    }

    public func setStatus(_ status: ProjectStatus, projectId: UUID) throws {
        guard let i = projects.firstIndex(where: { $0.id == projectId }) else { throw WorklogError.unknownProject }
        try mutate { projects[i].status = status }
    }

    public func deleteProject(_ id: UUID) throws {
        try mutate { projects.removeAll { $0.id == id }; entries.removeAll { $0.projectId == id } }
    }

    public func entryCount(inProject id: UUID) -> Int { entries.lazy.filter { $0.projectId == id }.count }

    @discardableResult
    public func addEntry(projectId: UUID, title: String, body: String = "", requester: String?, date: Day) throws -> Entry {
        try addEntry(projectId: projectId, title: title, body: body, requester: requester, dates: [date])
    }

    @discardableResult
    public func addEntry(projectId: UUID, title: String, body: String = "", requester: String?,
                         dates: some Sequence<Day>) throws -> Entry {
        let clean = try validated(Entry(id: UUID(), projectId: projectId, title: title, body: body,
                                        requester: requester, dates: Array(dates), createdAt: now()))
        try mutate { entries.append(clean) }
        return clean
    }

    public func updateEntry(_ entry: Entry) throws {
        guard let i = entries.firstIndex(where: { $0.id == entry.id }) else { throw WorklogError.unknownEntry }
        let clean = try validated(entry)
        try mutate { entries[i] = clean }
    }

    public func setPinned(_ pinned: Bool, entryId: UUID) throws {
        guard let i = entries.firstIndex(where: { $0.id == entryId }) else { throw WorklogError.unknownEntry }
        try mutate { entries[i].pinned = pinned }
    }

    public func deleteEntry(_ id: UUID) throws { try mutate { entries.removeAll { $0.id == id } } }

    public func entries(inProject id: UUID?) -> [Entry] {
        entries.filter { id == nil || $0.projectId == id }
            .sorted { ($0.lastDate, $0.createdAt) > ($1.lastDate, $1.createdAt) }
    }

    public func search(_ query: String) -> [Entry] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return [] }
        let names = Dictionary(projects.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        return entries(inProject: nil).filter { e in
            let text = [e.title, e.body, e.requester ?? "", names[e.projectId] ?? ""].joined(separator: "\n")
            return terms.allSatisfy { text.localizedStandardContains($0) }
        }
    }

    public func entries(on day: Day) -> [Entry] {
        entries.filter { $0.dates.contains(day) }.sorted { $0.createdAt < $1.createdAt }
    }

    public var projectsByRecentUse: [Project] {
        var last: [UUID: Date] = [:]
        for e in entries { last[e.projectId] = max(last[e.projectId] ?? .distantPast, e.createdAt) }
        let used = projects.filter { last[$0.id] != nil }.sorted { last[$0.id]! > last[$1.id]! }
        return used + projects.filter { last[$0.id] == nil }
    }

    public func pickerProjects(selected id: UUID?) -> [Project] {
        let recent = projectsByRecentUse
        return recent.filter { $0.status == .active } + recent.filter { $0.status == .waiting }
            + recent.filter { $0.status == .done && $0.id == id }
    }

    private func validName(_ raw: String, excluding id: UUID?) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw WorklogError.emptyName }
        guard !projects.contains(where: { $0.name == name && $0.id != id }) else { throw WorklogError.duplicateName }
        return name
    }

    private func validated(_ e: Entry) throws -> Entry {
        var e = e
        e.title = e.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !e.title.isEmpty else { throw WorklogError.emptyTitle }
        e.dates = Set(e.dates).sorted()
        guard !e.dates.isEmpty else { throw WorklogError.noDates }
        while e.body.last?.isWhitespace == true { e.body.removeLast() }
        guard projects.contains(where: { $0.id == e.projectId }) else { throw WorklogError.unknownProject }
        let r = e.requester?.trimmingCharacters(in: .whitespacesAndNewlines)
        e.requester = (r?.isEmpty ?? true) ? nil : r
        return e
    }

    private func mutate(_ change: () -> Void) throws {
        guard !isReadOnly else {
            throw WorklogError.saveFailed("데이터 파일을 읽을 수 없어 저장을 막았습니다: \(fileURL.path)")
        }
        let (p, e) = (projects, entries)
        change()
        do {
            let data = try Self.encoder.encode(WorklogFile(projects: projects, entries: entries))
            try data.write(to: fileURL, options: .atomic)
        } catch {
            (projects, entries) = (p, e)
            throw WorklogError.saveFailed(error.localizedDescription)
        }
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
    private static var decoder: JSONDecoder {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }
}
