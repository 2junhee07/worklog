import AppKit
import SwiftUI
import WorklogCore

@MainActor final class PanelController: NSObject, NSWindowDelegate {
    private static let widthKey = "panelWidth"
    private static let widthRange: ClosedRange<CGFloat> = 320...800
    private static var width: CGFloat {
        let saved = CGFloat(UserDefaults.standard.double(forKey: widthKey))
        return saved == 0 ? 360 : min(max(saved, widthRange.lowerBound), widthRange.upperBound)
    }

    private let state: PanelState
    private var panel: EdgePanel!
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var edgeTrigger = EdgeTrigger()
    private var autoHide = AutoHide()
    private var isShown = false
    private var side = EdgeSide.right
    private var awaitingEntry = false

    init(store: WorklogStore, state: PanelState) {
        self.state = state
        super.init()
        let root = PanelRootView(store: store, state: state, hide: { [weak self] in self?.hide() })
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        panel = EdgePanel(contentView: host)
        panel.delegate = self
    }

    func start() {
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "화면 끝 감지")
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func show(side: EdgeSide, on screen: NSScreen) {
        awaitingEntry = false
        guard !isShown else { panel.orderFrontRegardless(); return }
        isShown = true
        self.side = side
        state.draft.resetForReveal(today: .today())
        state.revealCount += 1
        autoHide.reset()
        let target = Self.edgeFrame(side, on: screen)
        if !panel.isVisible { panel.setFrame(offscreen(target), display: false) }
        panel.orderFrontRegardless()
        slide(to: target)
    }

    func hide() {
        guard isShown, !state.isPinned else { return }
        isShown = false
        slide(to: offscreen(panel.frame)) { [weak self] in
            guard let self, !self.isShown else { return }
            self.panel.orderOut(nil)
        }
    }

    func open() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        show(side: .right, on: screen)
        awaitingEntry = true
    }

    private func tick() {
        syncPin()
        let mouse = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        if !isShown {
            let screens = NSScreen.screens
            guard let side = edgeTrigger.update(point: mouse, screens: screens.map(\.frame),
                                                buttonsDown: NSEvent.pressedMouseButtons != 0, now: now),
                  let screen = screens.first(where: { edgeSide(at: mouse, screens: [$0.frame]) == side })
            else { return }
            show(side: side, on: screen)
        } else if !state.isPinned {
            let children = (panel.childWindows ?? []).filter(\.isVisible)
            let inside = ([panel] + children).contains { $0.frame.contains(mouse) }
            if inside { awaitingEntry = false }
            let editing = (panel.firstResponder as? NSTextView)?.string.isEmpty == false
            let typing = (panel.isKeyWindow && editing)
                || children.contains(where: \.isKeyWindow) || panel.attachedSheet != nil
            if !awaitingEntry, autoHide.update(mouseInside: inside, isTyping: typing, now: now) {
                hide()
            }
        }
    }

    private func syncPin() {
        let pinned = state.isPinned
        guard panel.isPinnedMode != pinned else { return }
        panel.isPinnedMode = pinned
        if !pinned { autoHide.reset() }
    }

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            if NSApp.keyWindow == nil { self?.hide() }
        }
    }

    func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool { false }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(width: min(max(frameSize.width, Self.widthRange.lowerBound), Self.widthRange.upperBound),
               height: sender.frame.height)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        UserDefaults.standard.set(Double(panel.frame.width), forKey: Self.widthKey)
        guard let screen = panel.screen ?? NSScreen.main else { return }
        panel.setFrame(Self.edgeFrame(side, on: screen), display: true)
    }

    private static func edgeFrame(_ side: EdgeSide, on screen: NSScreen) -> NSRect {
        let v = screen.visibleFrame
        return NSRect(x: side == .left ? v.minX : v.maxX - width, y: v.minY + 20,
                      width: width, height: v.height - 40)
    }

    private func offscreen(_ frame: NSRect) -> NSRect {
        frame.offsetBy(dx: side == .left ? -frame.width : frame.width, dy: 0)
    }

    private func slide(to frame: NSRect, then done: (@MainActor @Sendable () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            panel.animator().setFrame(frame, display: true)
        }, completionHandler: { MainActor.assumeIsolated { done?() } })
    }
}
