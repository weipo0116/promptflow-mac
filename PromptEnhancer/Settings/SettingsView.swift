import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let controller: AppController

    var body: some View {
        Form {
            ProviderSection(controller: controller)
            GeneralSection(controller: controller)
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ProviderSection: View {
    let controller: AppController

    @State private var key = ""
    @State private var isChecking = false
    @State private var problem: String?

    var body: some View {
        @Bindable var settings = controller.settings

        Section {
            if controller.hasKey {
                LabeledContent("API Key") {
                    HStack {
                        Label("已儲存在鑰匙圈", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        Button("移除") { perform { try controller.removeKey() } }
                    }
                }
            } else {
                HStack {
                    SecureField("API Key", text: $key, prompt: Text("貼上 \(controller.provider.name) API Key"))
                        .onSubmit(save)
                    if isChecking {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("儲存", action: save).disabled(key.isEmpty)
                    }
                }
                Link("取得 API Key", destination: controller.provider.keyPageURL)
            }
            if let problem { Text(problem).foregroundStyle(.red) }

            Picker("模型", selection: $settings.modelID) {
                ForEach(settings.models) { Text($0.name).tag($0.id) }
                if !settings.models.contains(where: { $0.id == settings.modelID }) {
                    Text(settings.modelID).tag(settings.modelID)
                }
            }
        } footer: {
            Text(controller.provider.dataNotice)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await controller.refreshModels() }
    }

    private func save() {
        guard !key.isEmpty, !isChecking else { return }
        isChecking = true
        problem = nil
        Task {
            defer { isChecking = false }
            do {
                try await controller.saveKey(key)
            } catch {
                problem = (error as? AIError)?.message ?? error.localizedDescription
            }
            if controller.hasKey { key = "" }
        }
    }

    private func perform(_ action: () throws -> Void) {
        do { try action(); problem = nil } catch { problem = error.localizedDescription }
    }
}

private struct GeneralSection: View {
    let controller: AppController

    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: String?
    @State private var hasAccess = SelectionReader.hasAccess

    var body: some View {
        @Bindable var settings = controller.settings

        Section {
            LabeledContent("快捷鍵") { ShortcutRecorder(controller: controller) }
            if let problem = controller.shortcutProblem { Text(problem).foregroundStyle(.red) }

            Toggle("帶入選取的文字", isOn: $settings.bringsInSelection)
                .onChange(of: settings.bringsInSelection) { _, isOn in
                    if isOn, !SelectionReader.hasAccess { SelectionReader.requestAccess() }
                }
            if settings.bringsInSelection, !hasAccess {
                HStack {
                    Text("需要「輔助使用」權限，只在你按下快捷鍵時讀取選取的文字。").foregroundStyle(.secondary)
                    Spacer()
                    Button("前往授權") { SelectionReader.openAccessSettings() }
                }
            }

            Toggle("失去焦點時隱藏", isOn: $settings.hidesWhenInactive)
            Toggle("登入時開啟", isOn: $opensAtLogin)
                .onChange(of: opensAtLogin) { _, isOn in setOpensAtLogin(isOn) }
            if let loginProblem { Text(loginProblem).foregroundStyle(.red) }
        }
        // The permission is granted in another app, and macOS sends no notice when that happens.
        .task(id: settings.bringsInSelection) {
            while settings.bringsInSelection, !Task.isCancelled {
                hasAccess = SelectionReader.hasAccess
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        guard isOn != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            try isOn ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
            loginProblem = nil
        } catch {
            loginProblem = error.localizedDescription
            opensAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

/// Click, then press the new combination. Esc keeps the current one.
private struct ShortcutRecorder: View {
    let controller: AppController

    @State private var monitor: Any?

    var body: some View {
        Button(monitor == nil ? controller.settings.shortcut.title : "請按下新的快捷鍵") {
            monitor == nil ? start() : stop()
        }
        .monospacedDigit()
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        // Released while recording, so that pressing the current combination reaches the recorder.
        GlobalShortcut.shared.unregister()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isEscape = event.keyCode == 53
            let shortcut = Shortcut(event: event)
            stop()
            if !isEscape { controller.setShortcut(shortcut) }
            return nil
        }
    }

    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        controller.registerShortcut()
    }
}
