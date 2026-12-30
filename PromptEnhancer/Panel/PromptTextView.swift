import AppKit
import Observation
import SwiftUI

/// Moves the keyboard focus between the two text fields of the panel.
@MainActor @Observable
final class PanelFocus {
    enum Field { case input, output }

    struct Request: Equatable {
        var id = 0
        var field = Field.input
        var selectsAll = false
    }

    private(set) var request = Request()

    func moveToInput(selectingAll: Bool) { move(to: .input, selectingAll: selectingAll) }

    func move(to field: Field, selectingAll: Bool = false) {
        request = Request(id: request.id + 1, field: field, selectsAll: selectingAll)
    }
}

/// A plain text field that grows with its text and then scrolls. It is an `NSTextView` because Enter has to keep
/// confirming candidates in Chinese input methods, which works only when the text system sees the key first.
struct PromptTextView: NSViewRepresentable {
    @Binding var text: String
    var label: String
    var placeholder = ""
    var fontSize: CGFloat
    var maxHeight: CGFloat
    var isEditable = true
    var field: PanelFocus.Field
    var focus: PanelFocus
    var onSubmit: (() -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = PlaceholderTextView(usingTextLayoutManager: false)
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = .width
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        // A prompt has to stay exactly as typed: no curly quotes, long dashes or corrections.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.writingToolsBehavior = .none
        textView.setAccessibilityLabel(label)
        textView.setAccessibilityIdentifier(field == .input ? "input" : "output")

        let style = NSMutableParagraphStyle()
        style.lineSpacing = fontSize * 0.22
        textView.style = [.font: NSFont.systemFont(ofSize: fontSize), .foregroundColor: NSColor.labelColor, .paragraphStyle: style]

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? PlaceholderTextView else { return }
        textView.isEditable = isEditable
        textView.placeholder = placeholder
        if textView.string != text, !textView.hasMarkedText() {
            let follows = !isEditable && scrollView.contentView.bounds.maxY >= textView.frame.maxY - 24
            textView.replaceAll(with: text)
            if follows { textView.scrollToEndOfDocument(nil) }
        }
        let request = focus.request
        if request.field == field, request.id != context.coordinator.handledFocus {
            context.coordinator.handledFocus = request.id
            // The view may not be in its window yet during an update.
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                if request.selectsAll { textView.selectAll(nil) }
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        guard let textView = nsView.documentView as? PlaceholderTextView,
              let width = proposal.width, width > 0, width < .infinity
        else { return nil }
        return CGSize(width: width, height: min(textView.height(forWidth: width), maxHeight))
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PromptTextView
        var handledFocus = 0

        init(_ parent: PromptTextView) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                guard let onSubmit = parent.onSubmit else { return false }
                if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                    textView.insertNewlineIgnoringFieldEditor(nil)
                } else {
                    onSubmit()
                }
                return true
            case #selector(NSResponder.insertTab(_:)), #selector(NSResponder.insertBacktab(_:)):
                parent.focus.move(to: parent.field == .input ? .output : .input)
                return true
            default:
                return false
            }
        }
    }
}

private final class PlaceholderTextView: NSTextView {
    var placeholder = "" { didSet { if placeholder != oldValue { needsDisplay = true } } }
    var style: [NSAttributedString.Key: Any] = [:] {
        didSet {
            typingAttributes = style
            font = style[.font] as? NSFont
            defaultParagraphStyle = style[.paragraphStyle] as? NSParagraphStyle
        }
    }

    func replaceAll(with text: String) {
        textStorage?.setAttributedString(NSAttributedString(string: text, attributes: style))
        typingAttributes = style
        undoManager?.removeAllActions(withTarget: textStorage as Any)
        needsDisplay = true
    }

    /// Measured separately from the visible layout, so that asking for a size never changes what is on screen.
    func height(forWidth width: CGFloat) -> CGFloat {
        let text = string.isEmpty || string.hasSuffix("\n") ? string + " " : string
        let bounds = NSAttributedString(string: text, attributes: style).boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(bounds.height) + 2
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        var attributes = style
        attributes[.foregroundColor] = NSColor.placeholderTextColor
        placeholder.draw(at: textContainerOrigin, withAttributes: attributes)
    }

    override func didChangeText() {
        super.didChangeText()
        // The placeholder is not part of the text layout, so it has to be redrawn by hand.
        if string.count <= 1 { needsDisplay = true }
    }
}
