import AppKit
import Carbon.HIToolbox

/// A key plus modifiers, in the form that Carbon's hot key API expects.
struct Shortcut: Codable, Equatable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let `default` = Shortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    init(event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers = 0
        if flags.contains(.command) { modifiers |= cmdKey }
        if flags.contains(.option) { modifiers |= optionKey }
        if flags.contains(.control) { modifiers |= controlKey }
        if flags.contains(.shift) { modifiers |= shiftKey }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(modifiers))
    }

    private func has(_ modifier: Int) -> Bool { modifiers & UInt32(modifier) != 0 }

    var title: String {
        var text = ""
        if has(controlKey) { text += "⌃" }
        if has(optionKey) { text += "⌥" }
        if has(shiftKey) { text += "⇧" }
        if has(cmdKey) { text += "⌘" }
        return text + keyName
    }

    /// Why this combination cannot be used, or `nil` when it is fine.
    var problem: String? {
        guard has(optionKey) || has(controlKey) || (has(cmdKey) && has(shiftKey)) else {
            return "請加上 ⌥ 或 ⌃，或使用 ⇧⌘ 組合，避免蓋掉一般 App 的快捷鍵。"
        }
        return isUsedBySystem ? "\(title) 已被 macOS 使用，請換一組。" : nil
    }

    private var isUsedBySystem: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr,
              let entries = list?.takeRetainedValue() as? [[String: Any]]
        else { return false }
        return entries.contains { entry in
            entry[kHISymbolicHotKeyEnabled as String] as? Bool == true
                && (entry[kHISymbolicHotKeyCode as String] as? NSNumber)?.uint32Value == keyCode
                && (entry[kHISymbolicHotKeyModifiers as String] as? NSNumber)?.uint32Value == modifiers
        }
    }

    private var keyName: String {
        let named: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
            kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        return named[Int(keyCode)] ?? printedKey ?? "#\(keyCode)"
    }

    /// The letter on the current Latin layout, also while a Chinese input method is active.
    private var printedKey: String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { buffer in
            UCKeyTranslate(
                buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress,
                UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length).uppercased()
    }
}

/// The system-wide hot key. This API reports only the registered combination, so it needs no permission and sees no other typing.
@MainActor
final class GlobalShortcut {
    static let shared = GlobalShortcut()

    var action: () -> Void = {}
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    private init() {}

    /// Returns `false` when macOS refuses the combination.
    @discardableResult
    func register(_ shortcut: Shortcut) -> Bool {
        unregister()
        installHandlerIfNeeded()
        let id = EventHotKeyID(signature: 0x5045_4E48, id: 1) // "PENH"
        return RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { GlobalShortcut.shared.action() }
            return noErr
        }, 1, &event, nil, &handler)
    }
}
