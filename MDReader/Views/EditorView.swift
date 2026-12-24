import AppKit
import SwiftUI

/// Plain-text Markdown editor backed by `NSTextView`.
struct EditorView: NSViewRepresentable {
    @Binding var text: String
    let controller: EditorController

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.textContainerInset = NSSize(width: 24, height: 22)
        textView.backgroundColor = .textBackgroundColor

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .regular),
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: paragraph,
        ]
        textView.font = attributes[.font] as? NSFont
        textView.defaultParagraphStyle = paragraph
        textView.typingAttributes = attributes
        textView.string = text

        controller.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }
        controller.textView = textView

        // Only push text in when it changed outside the text view (undo, revert).
        if textView.string != text {
            let selection = textView.selectedRange()
            textView.string = text
            let length = (text as NSString).length
            textView.setSelectedRange(NSRange(location: min(selection.location, length), length: 0))
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: EditorView

        init(_ parent: EditorView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }
    }
}

/// Lets toolbar buttons and menu commands act on the editor's text view.
@MainActor
final class EditorController {
    weak var textView: NSTextView?

    func bold() { wrapSelection(with: "**", placeholder: "bold text") }
    func italic() { wrapSelection(with: "*", placeholder: "italic text") }
    func strikethrough() { wrapSelection(with: "~~", placeholder: "text") }
    func inlineCode() { wrapSelection(with: "`", placeholder: "code") }

    /// Turns the selection into `[selection](url)` and selects `url`.
    func link() {
        guard let textView else { return }
        let range = textView.selectedRange()
        let selected = (textView.string as NSString).substring(with: range)
        let title = selected.isEmpty ? "link text" : selected
        let replacement = "[\(title)](url)"
        guard textView.shouldChangeText(in: range, replacementString: replacement) else { return }
        textView.insertText(replacement, replacementRange: range)
        let urlLocation = range.location + (title as NSString).length + 3
        textView.setSelectedRange(NSRange(location: urlLocation, length: 3))
        textView.window?.makeFirstResponder(textView)
    }

    /// Wraps the selection in `marker`, or unwraps it if it is already wrapped.
    func wrapSelection(with marker: String, placeholder: String) {
        guard let textView else { return }
        let range = textView.selectedRange()
        let selected = (textView.string as NSString).substring(with: range)
        let markerLength = (marker as NSString).length

        let replacement: String
        let newSelection: NSRange
        if selected.count >= marker.count * 2, selected.hasPrefix(marker), selected.hasSuffix(marker) {
            replacement = String(selected.dropFirst(marker.count).dropLast(marker.count))
            newSelection = NSRange(location: range.location, length: (replacement as NSString).length)
        } else {
            let inner = selected.isEmpty ? placeholder : selected
            replacement = marker + inner + marker
            newSelection = NSRange(location: range.location + markerLength, length: (inner as NSString).length)
        }

        textView.insertText(replacement, replacementRange: range)
        textView.setSelectedRange(newSelection)
        textView.window?.makeFirstResponder(textView)
    }

    /// Scrolls to a 1-based line and places the cursor at its start.
    func scrollToLine(_ line: Int) {
        guard let textView else { return }
        let string = textView.string as NSString
        var location = 0
        var current = 1
        while current < line, location < string.length {
            location = NSMaxRange(string.lineRange(for: NSRange(location: location, length: 0)))
            current += 1
        }
        let range = NSRange(location: min(location, string.length), length: 0)
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
    }
}
