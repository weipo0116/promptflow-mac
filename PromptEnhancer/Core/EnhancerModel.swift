import Foundation
import Observation

/// The state behind the panel. It knows nothing about windows, so all of its behaviour can be tested.
@MainActor @Observable
final class EnhancerModel {
    enum Phase: Equatable {
        case idle
        case waiting
        case streaming
        case done
        case failed(AIError)

        var isRunning: Bool { self == .waiting || self == .streaming }
    }

    var input = ""
    var output = "" {
        didSet { if !isReceiving, output != oldValue { outputWasEdited() } }
    }
    private(set) var questions: [String] = []
    private(set) var phase: Phase = .idle
    private(set) var justCopied = false
    var mode: EnhanceMode {
        didSet { if mode != oldValue { modeChanged(mode) } }
    }
    var showsComparison = false
    var showsHistory = false {
        didSet { if showsHistory { selectedHistoryIndex = 0 } }
    }
    private(set) var selectedHistoryIndex = 0
    /// The text that produced the current output, which the input field may have moved on from.
    private(set) var comparedInput = ""

    let history: HistoryStore

    @ObservationIgnored private let makeStream: (AIRequest) throws -> AsyncThrowingStream<String, Error>
    @ObservationIgnored private let selectedModel: () -> String
    @ObservationIgnored private let copyText: (String) -> Void
    @ObservationIgnored private let modeChanged: (EnhanceMode) -> Void
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var copiedReset: Task<Void, Never>?
    @ObservationIgnored private var currentItem: HistoryItem.ID?
    @ObservationIgnored private var isReceiving = false

    init(
        mode: EnhanceMode,
        history: HistoryStore,
        selectedModel: @escaping () -> String,
        makeStream: @escaping (AIRequest) throws -> AsyncThrowingStream<String, Error>,
        copyText: @escaping (String) -> Void,
        modeChanged: @escaping (EnhanceMode) -> Void = { _ in }
    ) {
        self.mode = mode
        self.history = history
        self.selectedModel = selectedModel
        self.makeStream = makeStream
        self.copyText = copyText
        self.modeChanged = modeChanged
    }

    var hasOutput: Bool { !output.isEmpty }
    var canRun: Bool { !phase.isRunning && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    // MARK: Enhancing

    func run() {
        guard canRun else { return }
        let draft = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let mode = mode
        receive { output = "" }
        questions = []
        currentItem = nil
        comparedInput = draft
        showsComparison = false
        showsHistory = false
        phase = .waiting

        let request = AIRequest(
            model: selectedModel(),
            instructions: PromptComposer.instructions(for: mode),
            input: PromptComposer.input(for: draft),
            thinksDeeper: mode == .analysis
        )
        task = Task { [weak self, makeStream] in
            var raw = ""
            do {
                for try await fragment in try makeStream(request) {
                    try Task.checkCancellation()
                    raw += fragment
                    self?.show(EnhancedText(raw: raw, isComplete: false))
                }
                try Task.checkCancellation()
                self?.finish(EnhancedText(raw: raw, isComplete: true), draft: draft, mode: mode)
            } catch {
                // A cancelled run has already been replaced or stopped, so it must not touch the state.
                guard !Task.isCancelled else { return }
                if !raw.isEmpty { self?.show(EnhancedText(raw: raw, isComplete: true)) }
                self?.phase = .failed(error as? AIError ?? .unknown(error.localizedDescription))
            }
        }
    }

    func stop() {
        guard phase.isRunning else { return }
        task?.cancel()
        phase = hasOutput ? .done : .idle
    }

    private func show(_ text: EnhancedText) {
        receive { output = text.prompt }
        questions = text.questions
        if hasOutput { phase = .streaming }
    }

    private func finish(_ text: EnhancedText, draft: String, mode: EnhanceMode) {
        guard !text.prompt.isEmpty else {
            phase = .failed(.emptyResponse)
            return
        }
        show(text)
        phase = .done
        let item = HistoryItem(original: draft, enhanced: text.prompt, mode: mode)
        currentItem = item.id
        history.add(item)
    }

    private func receive(_ change: () -> Void) {
        isReceiving = true
        change()
        isReceiving = false
    }

    private func outputWasEdited() {
        justCopied = false
    }

    /// Called when the panel closes, so that an edited result is what the history gives back later.
    func saveEdits() {
        if let currentItem, hasOutput, !phase.isRunning { history.update(currentItem, enhanced: output) }
    }

    // MARK: Other actions

    func copyResult() {
        guard hasOutput else { return }
        copyText(output)
        saveEdits()
        justCopied = true
        copiedReset?.cancel()
        copiedReset = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            self?.justCopied = false
        }
    }

    func startOver(with text: String = "") {
        saveEdits()
        task?.cancel()
        input = text
        receive { output = "" }
        questions = []
        phase = .idle
        currentItem = nil
        showsComparison = false
        showsHistory = false
    }

    func restore(_ item: HistoryItem) {
        startOver(with: item.original)
        receive { output = item.enhanced }
        comparedInput = item.original
        currentItem = item.id
        mode = item.mode
        phase = .done
    }

    func moveHistorySelection(by offset: Int) {
        guard !history.items.isEmpty else { return }
        selectedHistoryIndex = min(max(selectedHistoryIndex + offset, 0), history.items.count - 1)
    }

    func restoreSelectedHistory() {
        guard history.items.indices.contains(selectedHistoryIndex) else { return }
        restore(history.items[selectedHistoryIndex])
    }

    func clearHistory() {
        history.clear()
        currentItem = nil
        selectedHistoryIndex = 0
    }

    func perform(_ command: PanelCommand) {
        switch command {
        case .mode(let mode): self.mode = mode
        case .run: run()
        case .stop: stop()
        case .copyResult: copyResult()
        case .toggleComparison: if hasOutput, !phase.isRunning { showsHistory = false; showsComparison.toggle() }
        case .toggleHistory: showsHistory.toggle()
        case .newPrompt: startOver()
        case .openSettings: break
        }
    }
}
