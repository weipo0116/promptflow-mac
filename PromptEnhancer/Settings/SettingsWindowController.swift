import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow

    init(controller: AppController) {
        let hosting = NSHostingController(rootView: SettingsView(controller: controller))
        hosting.sizingOptions = .preferredContentSize
        window = SettingsWindow(contentViewController: hosting)
        super.init()
        window.delegate = self
        window.title = "設定"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
    }

    func show() {
        // macOS lets only an app with a Dock icon come to the front by itself. The icon goes away with the window.
        NSApp.setActivationPolicy(.regular)
        if !window.isVisible {
            window.layoutIfNeeded()
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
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
