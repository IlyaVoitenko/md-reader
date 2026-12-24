import AppKit
import SwiftUI

/// Plain-text Markdown editor backed by `NSTextView`, with light syntax
/// coloring and a centered column of text.
struct EditorView: NSViewRepresentable {
    @Binding var text: String
    let style: ReaderStyle
    let controller: EditorController
    /// Called with the 1-based line the cursor is on.
    var onCursorLineChange: (Int) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = MarkdownTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.delegate = context.coordinator
        textView.textStorage?.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.textContainerInset = NSSize(width: MarkdownTextView.minimumInset, height: 28)

        context.coordinator.apply(style, to: textView)
        textView.string = text

        controller.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }
        controller.textView = textView

        if context.coordinator.highlighter.style != style {
            context.coordinator.apply(style, to: textView)
        }

        // Only push text in when it changed outside the text view (undo, revert).
        if textView.string != text {
            let selection = textView.selectedRange()
            textView.string = text
            let length = (text as NSString).length
            textView.setSelectedRange(NSRange(location: min(selection.location, length), length: 0))
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {
        var parent: EditorView
        var highlighter: MarkdownHighlighter

        init(_ parent: EditorView) {
            self.parent = parent
            self.highlighter = MarkdownHighlighter(style: parent.style)
        }

        func apply(_ style: ReaderStyle, to textView: NSTextView) {
            highlighter = MarkdownHighlighter(style: style)
            textView.backgroundColor = NSColor(hex: style.palette.background)
            textView.drawsBackground = !style.usesGlassBackground
            textView.insertionPointColor = NSColor(hex: style.palette.accent)
            textView.selectedTextAttributes = [
                .backgroundColor: NSColor(hex: style.palette.highlight),
                .foregroundColor: NSColor(hex: style.palette.text),
            ]
            textView.typingAttributes = highlighter.baseAttributes
            if let storage = textView.textStorage {
                storage.beginEditing()
                highlighter.highlight(storage)
                storage.endEditing()
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            let string = textView.string as NSString
            let location = min(textView.selectedRange().location, string.length)
            var line = 1
            string.enumerateSubstrings(
                in: NSRange(location: 0, length: location),
                options: [.byLines, .substringNotRequired]
            ) { _, _, enclosing, _ in
                // Count only lines that end before the cursor.
                if NSMaxRange(enclosing) <= location, enclosing.length > 0,
                   string.character(at: NSMaxRange(enclosing) - 1) == 10 || string.character(at: NSMaxRange(enclosing) - 1) == 13 {
                    line += 1
                }
            }
            parent.onCursorLineChange(line)
        }

        func textStorage(
            _ textStorage: NSTextStorage,
            didProcessEditing editedMask: NSTextStorageEditActions,
            range editedRange: NSRange,
            changeInLength delta: Int
        ) {
            guard editedMask.contains(.editedCharacters) else { return }
            highlighter.highlight(textStorage)
        }
    }
}

/// Text view that keeps its text in a centered column on wide windows.
final class MarkdownTextView: NSTextView {
    static let minimumInset: CGFloat = 32
    static let maximumContentWidth: CGFloat = 760

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let inset = max(Self.minimumInset, ((newSize.width - Self.maximumContentWidth) / 2).rounded())
        if abs(textContainerInset.width - inset) >= 1 {
            textContainerInset = NSSize(width: inset, height: textContainerInset.height)
        }
    }
}

/// Colors Markdown syntax in the editor: headings, emphasis, code, links,
/// quotes and list markers.
struct MarkdownHighlighter {
    let style: ReaderStyle

    private let font: NSFont
    private let boldFont: NSFont
    private let italicFont: NSFont
    private let text: NSColor
    private let secondary: NSColor
    private let accent: NSColor
    private let code: NSColor

    /// Documents longer than this are left uncolored to keep typing fast.
    static let limit = 300_000

    init(style: ReaderStyle) {
        self.style = style
        let size = max(12, style.size - 4)
        font = .monospacedSystemFont(ofSize: size, weight: .regular)
        boldFont = .monospacedSystemFont(ofSize: size, weight: .bold)
        italicFont = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
        text = NSColor(hex: style.palette.text)
        secondary = NSColor(hex: style.palette.secondary)
        accent = NSColor(hex: style.palette.accent)
        code = NSColor(hex: style.palette.code)
    }

    var baseAttributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        return [.font: font, .foregroundColor: text, .paragraphStyle: paragraph]
    }

    func highlight(_ storage: NSTextStorage) {
        let full = NSRange(location: 0, length: storage.length)
        storage.setAttributes(baseAttributes, range: full)
        guard storage.length <= Self.limit else { return }
        let string = storage.string

        Self.heading.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.font, value: boldFont, range: match.range)
            storage.addAttribute(.foregroundColor, value: accent, range: match.range(at: 1))
        }
        Self.quote.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.foregroundColor, value: secondary, range: match.range)
        }
        Self.listMarker.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.foregroundColor, value: accent, range: match.range(at: 1))
        }
        Self.bold.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.font, value: boldFont, range: match.range)
        }
        Self.italic.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.font, value: italicFont, range: match.range)
        }
        Self.link.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.foregroundColor, value: accent, range: match.range(at: 1))
            storage.addAttribute(.foregroundColor, value: secondary, range: match.range(at: 2))
        }
        Self.inlineCode.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.foregroundColor, value: code, range: match.range)
        }
        // Fenced blocks last: nothing inside them is Markdown.
        Self.fence.enumerateMatches(in: string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.font, value: font, range: match.range)
            storage.addAttribute(.foregroundColor, value: code, range: match.range)
        }
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns are constants, so a failure here is a programming error.
        try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
    }

    private static let heading = regex(#"^(#{1,6})[ \t]+.*$"#)
    private static let quote = regex(#"^[ \t]*>.*$"#)
    private static let listMarker = regex(#"^[ \t]*([-*+]|\d+[.)])[ \t]+(?:\[[ xX]\][ \t]+)?"#)
    private static let bold = regex(#"(\*\*|__)(?=\S)[^\n]+?(?<=\S)\1"#)
    private static let italic = regex(#"(?<![*\w\\])\*(?=[^\s*])[^*\n]+?(?<=[^\s*])\*(?!\*)"#)
    private static let link = regex(#"!?\[([^\]\n]*)\](\([^)\n]*\))"#)
    private static let inlineCode = regex(#"`[^`\n]+`"#)
    private static let fence = regex(#"^[ \t]*(```|~~~)[^\n]*\n[\s\S]*?^[ \t]*\1[ \t]*$"#)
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
        textView.insertText("[\(title)](url)", replacementRange: range)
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

    /// Shows the text view's find bar, or moves to the next or previous match.
    func find(_ action: NSTextFinder.Action) {
        guard let textView else { return }
        let item = NSMenuItem()
        item.tag = action.rawValue
        textView.window?.makeFirstResponder(textView)
        textView.performTextFinderAction(item)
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
