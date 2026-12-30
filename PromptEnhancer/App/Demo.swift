#if DEBUG
import AppKit

/// Canned answers for UI tests, started with the `-demo` argument. Not part of release builds.
@MainActor
enum Demo {
    nonisolated static var isActive: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }

    static func freshDefaults() -> UserDefaults {
        let name = "PromptEnhancerDemo"
        UserDefaults.standard.removePersistentDomain(forName: name)
        return UserDefaults(suiteName: name)!
    }

    private static var backdrop: NSWindow?

    static func prepare(_ controller: AppController) {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if arguments.contains("-backdrop") { showBackdrop() }
        if arguments.contains("-settings") {
            controller.showSettings()
        } else {
            controller.showPanel()
        }
    }

    /// Something colourful behind the panel, to judge the glass by.
    private static func showBackdrop() {
        guard let frame = NSScreen.main?.frame else { return }
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let view = NSView(frame: frame)
        view.wantsLayer = true
        let colors: [NSColor] = [.systemTeal, .systemIndigo, .systemOrange, .systemPink, .systemGreen, .white, .black]
        for (index, color) in colors.enumerated() {
            let stripe = CALayer()
            stripe.backgroundColor = color.cgColor
            stripe.frame = CGRect(x: CGFloat(index) * frame.width / 7, y: 0, width: frame.width / 7, height: frame.height)
            view.layer?.addSublayer(stripe)
        }
        window.contentView = view
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        backdrop = window
    }

    struct Provider: AIProvider {
        let id = "demo"
        let name = "Gemini"
        let keyPageURL = GeminiProvider().keyPageURL
        let dataNotice = GeminiProvider().dataNotice
        let defaultModels = GeminiProvider().defaultModels

        func models(apiKey: String) async throws -> [AIModel] { defaultModels }

        func stream(_ request: AIRequest, apiKey: String) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { continuation in
                let task = Task {
                    if request.input.contains("rate limit") {
                        try? await Task.sleep(for: .milliseconds(300))
                        continuation.finish(throwing: AIError.rateLimited(retryAfter: 34))
                        return
                    }
                    let answer = """
                        請規劃一份東京五天四夜的自由行行程。

                        條件：
                        - 兩位大人，每人預算 4 萬台幣（不含機票）
                        - 喜歡咖啡廳與設計展，不安排迪士尼
                        - 每天最多三個主要景點

                        請以表格列出每天的上午、下午、晚上安排，並附上交通方式與預估花費。
                        \(PromptComposer.notesMarker)
                        - 預計幾月出發？
                        - 住宿地點已經決定了嗎？
                        """
                    for character in answer {
                        try? await Task.sleep(for: .milliseconds(4))
                        continuation.yield(String(character))
                    }
                    continuation.finish()
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }
    }
}
#endif
