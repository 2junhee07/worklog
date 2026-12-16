import Foundation

public enum ProjectStatus: String, Codable, CaseIterable, Sendable {
    case active, waiting, done
}

public struct Project: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public let createdAt: Date
    public var status: ProjectStatus = .active
}

extension Project {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        status = try c.decodeIfPresent(ProjectStatus.self, forKey: .status) ?? .active
    }
}

public struct Entry: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var projectId: UUID
    public var title: String
    public var body: String
    public var requester: String?
    public var dates: [Day]
    public let createdAt: Date
    public var pinned = false

    public init(id: UUID, projectId: UUID, title: String, body: String = "", requester: String?, dates: [Day],
                createdAt: Date) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.body = body
        self.requester = requester
        self.dates = dates
        self.createdAt = createdAt
    }

    public init(id: UUID, projectId: UUID, title: String, body: String = "", requester: String?, date: Day,
                createdAt: Date) {
        self.init(id: id, projectId: projectId, title: title, body: body, requester: requester, dates: [date],
                  createdAt: createdAt)
    }

    public var date: Day { dates[0] }
    public var lastDate: Day { dates[dates.count - 1] }

    public var bodyLines: [String] {
        body.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

extension Entry {
    private enum CodingKeys: String, CodingKey { case id, projectId, title, body, requester, date, dates, createdAt, pinned }
    private enum LegacyKeys: String, CodingKey { case content }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        projectId = try c.decode(UUID.self, forKey: .projectId)
        title = try c.decodeIfPresent(String.self, forKey: .title)
            ?? decoder.container(keyedBy: LegacyKeys.self).decode(String.self, forKey: .content)
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        requester = try c.decodeIfPresent(String.self, forKey: .requester)
        let first = try c.decode(Day.self, forKey: .date)
        dates = Set((try c.decodeIfPresent([Day].self, forKey: .dates) ?? []) + [first]).sorted()
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(projectId, forKey: .projectId)
        try c.encode(title, forKey: .title)
        try c.encode(body, forKey: .body)
        try c.encodeIfPresent(requester, forKey: .requester)
        try c.encode(date, forKey: .date)
        if dates.count > 1 { try c.encode(dates, forKey: .dates) }
        try c.encode(createdAt, forKey: .createdAt)
        if pinned { try c.encode(true, forKey: .pinned) }
    }
}

func mergedBatches(_ entries: [Entry]) -> [Entry] {
    var out: [Entry] = []
    for e in entries {
        if let i = out.firstIndex(where: {
            $0.projectId == e.projectId && $0.createdAt == e.createdAt && $0.title == e.title
                && $0.body == e.body && $0.requester == e.requester
        }) {
            out[i].dates = Set(out[i].dates + e.dates).sorted()
        } else {
            out.append(e)
        }
    }
    return out
}

extension Sequence<Entry> {
    public func groupedByDay() -> [(day: Day, entries: [Entry])] {
        Dictionary(grouping: self, by: \.lastDate).map { (day: $0.key, entries: $0.value) }.sorted { $0.day > $1.day }
    }
}

struct WorklogFile: Codable {
    var version: Int = 1
    var projects: [Project]
    var entries: [Entry]
}

public enum WorklogError: Error, Equatable {
    case emptyName, duplicateName, emptyTitle, noDates, unknownProject, unknownEntry, saveFailed(String)
}
