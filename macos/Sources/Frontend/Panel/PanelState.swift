import Observation
import WorklogCore

@MainActor @Observable final class PanelState {
    var isPinned = false
    var revealCount = 0
    var draft = Draft(date: .today())
    var tab = Tab.list
    var doneExpanded = false
    var search = ""
    var errorMessage: String?
    var memo: Entry? { didSet { errorMessage = nil } }

    enum Tab: String, CaseIterable { case list = "목록", calendar = "캘린더", week = "주간" }

    @discardableResult
    func attempt(_ mutation: () throws -> Void) -> Bool {
        do {
            try mutation()
            errorMessage = nil
            return true
        } catch {
            errorMessage = switch error as? WorklogError {
            case .emptyTitle: "제목을 입력하세요"
            case .noDates: "날짜를 고르세요"
            case .emptyName: "사업 이름을 입력하세요"
            case .duplicateName: "같은 이름의 사업이 이미 있습니다"
            case .unknownProject: "사업을 선택하세요"
            case .unknownEntry: "기록을 찾을 수 없습니다"
            case .saveFailed(let reason): "저장하지 못했습니다: \(reason)"
            case nil: error.localizedDescription
            }
            return false
        }
    }
}
