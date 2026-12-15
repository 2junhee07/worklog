import Foundation

public struct WeekGroup: Equatable, Sendable {
    public let project: Project
    public let entries: [Entry]
}

public func weekGroups(weekStart: Day, projects: [Project], entries: [Entry]) -> [WeekGroup] {
    let range = weekStart...weekStart.adding(days: 6)
    return projects.compactMap { project in
        let mine = entries
            .filter { $0.projectId == project.id && $0.dates.contains(where: range.contains) }
            .sorted { ($0.dates.first(where: range.contains)!, $0.createdAt) < ($1.dates.first(where: range.contains)!, $1.createdAt) }
        return mine.isEmpty ? nil : WeekGroup(project: project, entries: mine)
    }
}

public func weekSummaryText(_ groups: [WeekGroup]) -> String {
    groups.map { g in
        let lines = g.entries.flatMap { en in
            ["- \(shortDatesLabel(en.dates)) \(en.title)" + (en.requester.map { " (\($0))" } ?? "")]
                + en.bodyLines.map { "  " + $0 }
        }
        return (["[\(g.project.name)]"] + lines).joined(separator: "\n")
    }.joined(separator: "\n\n")
}
