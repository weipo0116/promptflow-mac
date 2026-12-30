import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let window: NSWindow

    init(controller: AppController) {
        let hosting = NSHostingController(rootView: SettingsView(controller: controller))
        hosting.sizingOptions = .preferredContentSize
        window = SettingsWindow(contentViewController: hosting)
        window.title = "設定"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

private final class SettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command, event.keyCode == 13 { // ⌘W
            performClose(nil)
            return true
        }
        return performEditCommand(for: event) || super.performKeyEquivalent(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        performClose(sender)
    }
}
