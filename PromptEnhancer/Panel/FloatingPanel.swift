import AppKit

/// A Spotlight-style window: no title bar, takes the keyboard without bringing the whole app to the front.
final class FloatingPanel: NSPanel {
    /// Returns `true` when the key press was used.
    var keyPressed: (NSEvent) -> Bool = { _ in false }

    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: PanelView.width + 2 * PanelView.margin, height: 200),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        self.contentView = contentView
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        title = "Prompt Enhancer"
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        // While an input method is composing, every key belongs to it.
        if event.type == .keyDown, !isComposingText, keyPressed(event) { return }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if !isComposingText, keyPressed(event) { return true }
        return performEditCommand(for: event) || super.performKeyEquivalent(with: event)
    }

    private var isComposingText: Bool {
        (firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }
}

extension NSWindow {
    /// An app without a Dock icon cannot rely on its Edit menu, so cut, copy, paste and undo are handled here.
    func performEditCommand(for event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        let positions: [UInt16: String] = [0: "a", 6: "z", 7: "x", 8: "c", 9: "v"]
        let typed = event.charactersIgnoringModifiers?.lowercased()
        let key = typed.flatMap { $0.allSatisfy(\.isASCII) ? $0 : nil } ?? positions[event.keyCode]
        let action: Selector? = switch (key, event.modifierFlags.intersection([.command, .shift, .option, .control])) {
        case ("x", .command): #selector(NSText.cut(_:))
        case ("c", .command): #selector(NSText.copy(_:))
        case ("v", .command): #selector(NSText.paste(_:))
        case ("a", .command): #selector(NSText.selectAll(_:))
        case ("z", .command): Selector(("undo:"))
        case ("z", [.command, .shift]): Selector(("redo:"))
        default: nil
        }
        guard let action else { return false }
        return NSApp.sendAction(action, to: nil, from: self)
    }
}
