import AppKit

final class EdgePanel: NSPanel {
    init(contentView: NSView) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        self.contentView = contentView
        isMovable = false
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let action = Self.editAction(for: event),
           firstResponder?.tryToPerform(action, with: self) == true {
            return
        }
        super.sendEvent(event)
    }

    private static func editAction(for event: NSEvent) -> Selector? {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        switch (flags, event.keyCode) {
        case (.command, 7): return #selector(NSText.cut(_:))
        case (.command, 8): return #selector(NSText.copy(_:))
        case (.command, 9): return #selector(NSText.paste(_:))
        case (.command, 0): return #selector(NSResponder.selectAll(_:))
        case (.command, 6): return Selector(("undo:"))
        case ([.command, .shift], 6): return Selector(("redo:"))
        default: return nil
        }
    }

    var isPinnedMode: Bool {
        get { styleMask.contains(.resizable) }
        set { if newValue { styleMask.insert(.resizable) } else { styleMask.remove(.resizable) } }
    }
}
