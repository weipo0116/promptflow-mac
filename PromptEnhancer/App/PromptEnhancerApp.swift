import SwiftUI

@main
struct PromptEnhancerApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Prompt Enhancer", systemImage: "character.cursor.ibeam") {
            MenuContent(controller: delegate.controller)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = AppController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
    }

    /// Opening the app again from Finder or Spotlight shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller.showPanel()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.model.saveEdits()
    }
}

private struct MenuContent: View {
    let controller: AppController

    var body: some View {
        @Bindable var model = controller.model

        Button("開啟") { controller.showPanel() }
        Button("優化剪貼簿內容") { controller.enhanceClipboard() }

        Divider()

        Picker("模式", selection: $model.mode) {
            ForEach(EnhanceMode.allCases) { Text($0.title).tag($0) }
        }
        Menu("最近紀錄") {
            ForEach(controller.history.items.prefix(8)) { item in
                Button(item.original.firstLine(limit: 32)) { controller.openHistoryItem(item) }
            }
            Divider()
            Button("清除紀錄") { model.clearHistory() }
        }
        .disabled(controller.history.items.isEmpty)

        Divider()

        Button("設定…") { controller.showSettings() }
            .keyboardShortcut(",")
        Button("結束 Prompt Enhancer") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

extension String {
    func firstLine(limit: Int) -> String {
        let line = split(whereSeparator: \.isNewline).first.map(String.init) ?? self
        return line.count > limit ? line.prefix(limit) + "…" : line
    }
}
