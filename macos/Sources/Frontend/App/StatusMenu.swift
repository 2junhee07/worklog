import AppKit
import ServiceManagement
import WorklogCore

@MainActor final class StatusMenu: NSObject {
    private let controller: PanelController
    private let loginItem = NSMenuItem(title: "로그인 시 자동 실행", action: #selector(toggleLoginItem), keyEquivalent: "")
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(controller: PanelController) {
        self.controller = controller
        super.init()
        item.button?.image = NSImage(systemSymbolName: "list.bullet.clipboard", accessibilityDescription: "업무관리")
        let menu = NSMenu()
        menu.addItem(withTitle: "패널 열기", action: #selector(openPanel), keyEquivalent: "").target = self
        menu.addItem(withTitle: "데이터 폴더 열기", action: #selector(openDataFolder), keyEquivalent: "").target = self
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.delegate = self
        item.menu = menu
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            NSLog("로그인 항목 변경 실패: \(error)")
        }
    }

    @objc private func openPanel() { controller.open() }

    @objc private func openDataFolder() {
        NSWorkspace.shared.open(WorklogStore.defaultFileURL().deletingLastPathComponent())
    }
}

extension StatusMenu: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
}
