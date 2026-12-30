import AppKit
import SwiftUI

/// Shows, hides, places and resizes the panel, and routes its key presses.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private unowned let controller: AppController
    private let focus = PanelFocus()
    private var panel: FloatingPanel!
    private var isHiding = false

    private var model: EnhancerModel { controller.model }
    private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    init(controller: AppController) {
        self.controller = controller
        super.init()
        let root = PanelView(
            model: controller.model,
            focus: focus,
            openSettings: { [weak controller] in controller?.showSettings() },
            heightChanged: { [weak self] in self?.resize(to: $0) }
        )
        let hostingView = NSHostingView(rootView: root)
        hostingView.sizingOptions = []
        panel = FloatingPanel(contentView: hostingView)
        panel.delegate = self
        panel.keyPressed = { [weak self] in self?.handle($0) ?? false }
    }

    var isVisible: Bool { panel.isVisible && !isHiding }

    // MARK: Showing

    func show() {
        isHiding = false
        if !panel.isVisible {
            panel.contentView?.layoutSubtreeIfNeeded()
            place()
            panel.alphaValue = 0
        }
        panel.orderFrontRegardless()
        panel.makeKey()
        focus.moveToInput(selectingAll: true)
        fade(to: 1, duration: 0.14)
    }

    func hide() {
        guard isVisible else { return }
        isHiding = true
        model.saveEdits()
        model.showsHistory = false
        fade(to: 0, duration: 0.1) { [weak self] in
            // The panel may have been shown again while it was fading out.
            guard let self, isHiding else { return }
            isHiding = false
            panel.orderOut(nil)
        }
    }

    private func fade(to alpha: CGFloat, duration: TimeInterval, completion: @escaping @MainActor () -> Void = {}) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reducesMotion ? 0 : duration
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated(completion)
        }
    }

    // MARK: Position and size

    /// Centred on the screen that holds the pointer, a little above the middle so there is room to grow.
    private func place() {
        let pointer = NSEvent.mouseLocation
        guard let area = (NSScreen.screens.first { $0.frame.contains(pointer) } ?? .main)?.visibleFrame else { return }
        let size = panel.frame.size
        let top = area.maxY - area.height * 0.24
        panel.setFrame(NSRect(x: area.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height), display: true)
    }

    /// Grows downwards from a fixed top edge, and moves up only when it would leave the screen.
    private func resize(to height: CGFloat) {
        guard let panel, height > 0 else { return }
        var frame = panel.frame
        frame.origin.y = frame.maxY - height
        frame.size.height = height
        if panel.isVisible, let area = panel.screen?.visibleFrame {
            frame.origin.y = max(frame.origin.y, area.minY + 8)
        }
        guard panel.isVisible, !reducesMotion else {
            panel.setFrame(frame, display: true)
            panel.invalidateShadow()
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(frame, display: true)
        } completionHandler: { [weak panel] in
            MainActor.assumeIsolated { panel?.invalidateShadow() }
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        // A running request keeps going, and its result is there when the panel comes back.
        if controller.settings.hidesWhenInactive { hide() }
    }

    // MARK: Keyboard

    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])

        if flags.isEmpty {
            switch event.keyCode {
            case 53: // Esc
                if model.showsHistory {
                    model.showsHistory = false
                } else {
                    model.stop()
                    hide()
                }
                return true
            case 125 where model.showsHistory: model.moveHistorySelection(by: 1); return true
            case 126 where model.showsHistory: model.moveHistorySelection(by: -1); return true
            case 36 where model.showsHistory, 76 where model.showsHistory: model.restoreSelectedHistory(); return true
            default: return false
            }
        }

        // ⌘C copies the selection as usual, and the whole result when nothing is selected.
        if flags == .command, event.keyCode == 8, model.hasOutput,
           (panel.firstResponder as? NSTextView)?.selectedRange().length == 0 {
            model.copyResult()
            return true
        }

        var modifiers: PanelCommand.Modifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.control) { modifiers.insert(.control) }
        guard let command = PanelCommand.resolve(
            characters: event.charactersIgnoringModifiers, keyCode: event.keyCode, modifiers: modifiers
        ) else { return false }

        if command == .openSettings { controller.showSettings() } else { model.perform(command) }
        if command == .newPrompt { focus.moveToInput(selectingAll: false) }
        return true
    }
}
