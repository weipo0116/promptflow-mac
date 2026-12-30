import AppKit
import ApplicationServices

/// Reads the selected text of the app in front. It runs only when the user turned the feature on,
/// granted Accessibility access, and has just pressed the shortcut.
@MainActor
enum SelectionReader {
    static var hasAccess: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt that leads to System Settings.
    static func requestAccess() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static func openAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    static func selectedText() -> String? {
        guard hasAccess,
              let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return nil }

        let element = AXUIElementCreateApplication(app.processIdentifier)
        // An app that has stopped responding must not hold the panel back.
        AXUIElementSetMessagingTimeout(element, 0.25)
        guard let focused = value(kAXFocusedUIElementAttribute, of: element),
              CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return nil }
        let field = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(field, 0.25)

        guard value(kAXSubroleAttribute, of: field) as? String != kAXSecureTextFieldSubrole,
              let text = value(kAXSelectedTextAttribute, of: field) as? String
        else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }
}
