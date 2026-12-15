import AppKit
import ServiceManagement
import WorklogCore

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: PanelController?
    private var statusMenu: StatusMenu?
    private var lockFD: Int32 = -1

    func applicationDidFinishLaunching(_ notification: Notification) {
        let fileURL = WorklogStore.defaultFileURL()
        lockFD = open(fileURL.deletingLastPathComponent().appendingPathComponent(".lock").path, O_CREAT | O_RDWR, 0o600)
        if lockFD < 0 || flock(lockFD, LOCK_EX | LOCK_NB) != 0 {
            alert("업무관리가 이미 실행 중입니다")
            NSApp.terminate(nil)
            return
        }
        let store = WorklogStore(fileURL: fileURL)
        let controller = PanelController(store: store, state: PanelState())
        self.controller = controller
        statusMenu = StatusMenu(controller: controller)
        controller.start()

        if !UserDefaults.standard.bool(forKey: "didOfferLoginItem") {
            do { try SMAppService.mainApp.register() } catch { NSLog("로그인 항목 등록 실패: \(error)") }
            UserDefaults.standard.set(true, forKey: "didOfferLoginItem")
        }

        if let moved = store.recoveredBrokenFile {
            alert("데이터 파일을 읽을 수 없어 따로 보관했습니다: \(moved.path)")
        } else if store.isReadOnly {
            alert("데이터 파일을 읽을 수 없어 저장을 막았습니다: \(fileURL.path)")
        }
    }

    private func alert(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        NSApp.activate()
        alert.runModal()
    }
}
