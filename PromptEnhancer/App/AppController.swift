import AppKit
import Observation

/// Creates the parts of the app and connects them.
@MainActor @Observable
final class AppController {
    let settings: AppSettings
    let history: HistoryStore
    let model: EnhancerModel
    let provider: any AIProvider

    private(set) var hasKey: Bool
    /// Set when macOS or another check refuses the current shortcut.
    private(set) var shortcutProblem: String?

    @ObservationIgnored private let keychain: Keychain
    @ObservationIgnored private var panel: PanelController?
    @ObservationIgnored private var settingsWindow: SettingsWindowController?

    init() {
        var provider: any AIProvider = ProviderCatalog.current
        var defaults = UserDefaults.standard
        var folder = URL.applicationSupportDirectory.appending(path: "Prompt Enhancer")
        var keychain = Keychain()
        #if DEBUG
        if Demo.isActive {
            provider = Demo.Provider()
            defaults = Demo.freshDefaults()
            folder = URL.temporaryDirectory.appending(path: "PromptEnhancerDemo-\(UUID().uuidString)")
            keychain = Keychain(service: "PromptEnhancerDemo")
        }
        #endif

        let settings = AppSettings(defaults: defaults, provider: provider)
        let history = HistoryStore(fileURL: folder.appending(path: "history.json"))
        self.provider = provider
        self.settings = settings
        self.history = history
        self.keychain = keychain
        hasKey = keychain.key(for: provider.id) != nil
        model = EnhancerModel(
            mode: settings.mode,
            history: history,
            selectedModel: { settings.modelID },
            makeStream: { [provider, keychain] request in
                #if DEBUG
                if Demo.isActive { return provider.stream(request, apiKey: "demo") }
                #endif
                guard let key = keychain.key(for: provider.id) else { throw AIError.missingKey }
                return provider.stream(request, apiKey: key)
            },
            copyText: { text in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            },
            modeChanged: { settings.mode = $0 }
        )
    }

    func start() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        panel = PanelController(controller: self)
        GlobalShortcut.shared.action = { [weak self] in self?.shortcutPressed() }
        registerShortcut()
        #if DEBUG
        if Demo.isActive { Demo.prepare(self); return }
        #endif
        if !hasKey { showSettings() }
    }

    // MARK: Panel

    private func shortcutPressed() {
        guard let panel else { return }
        if panel.isVisible {
            panel.hide()
        } else {
            // Read the selection first: once the panel is in front, the other app may drop it.
            showPanel(with: settings.bringsInSelection ? SelectionReader.selectedText() : nil)
        }
    }

    func showPanel(with text: String? = nil) {
        if let text { model.startOver(with: text) }
        panel?.show()
    }

    func enhanceClipboard() {
        showPanel(with: NSPasteboard.general.string(forType: .string))
        model.run()
    }

    func openHistoryItem(_ item: HistoryItem) {
        model.restore(item)
        panel?.show()
    }

    func showSettings() {
        panel?.hide()
        if settingsWindow == nil { settingsWindow = SettingsWindowController(controller: self) }
        settingsWindow?.show()
    }

    // MARK: Shortcut

    func setShortcut(_ shortcut: Shortcut) {
        if let problem = shortcut.problem {
            shortcutProblem = problem
            GlobalShortcut.shared.register(settings.shortcut)
            return
        }
        guard GlobalShortcut.shared.register(shortcut) else {
            shortcutProblem = "\(shortcut.title) 無法使用，請換一組。"
            GlobalShortcut.shared.register(settings.shortcut)
            return
        }
        settings.shortcut = shortcut
        shortcutProblem = nil
    }

    func registerShortcut() {
        let shortcut = settings.shortcut
        let isRegistered = GlobalShortcut.shared.register(shortcut)
        shortcutProblem = shortcut.problem ?? (isRegistered ? nil : "\(shortcut.title) 無法使用，請換一組。")
    }

    // MARK: API key

    /// Checks the key with the provider before saving it. A key that could not be checked, for example offline, is still saved.
    func saveKey(_ key: String) async throws {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        var warning: AIError?
        do {
            updateModels(try await provider.models(apiKey: key))
        } catch AIError.invalidKey {
            throw AIError.invalidKey
        } catch {
            warning = error as? AIError
        }
        try keychain.setKey(key, for: provider.id)
        hasKey = true
        if let warning { throw warning }
    }

    func removeKey() throws {
        try keychain.removeKey(for: provider.id)
        hasKey = false
    }

    func refreshModels() async {
        guard hasKey, let key = keychain.key(for: provider.id),
              let models = try? await provider.models(apiKey: key)
        else { return }
        updateModels(models)
    }

    private func updateModels(_ models: [AIModel]) {
        guard !models.isEmpty else { return }
        settings.models = models
    }
}
