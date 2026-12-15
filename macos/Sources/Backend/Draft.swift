import Foundation

public struct Draft: Equatable, Sendable {
    public var title: String = ""
    public var body: String = ""
    public var projectId: UUID? = nil
    public var requester: String = ""
    public var dates: Set<Day>

    public init(date: Day) { dates = [date] }

    public mutating func resetForReveal(today: Day) { dates = [today] }
    public mutating func clearAfterSave() { title = ""; body = ""; requester = "" }
}
