import Foundation
import Markdown

/// A heading in the document, used for the sidebar outline.
struct OutlineItem: Identifiable, Equatable, Sendable {
    /// Position of the heading among all headings in the document (0-based).
    let id: Int
    /// Heading level, 1...6.
    let level: Int
    let title: String
    /// 1-based line of the heading in the source text.
    let line: Int
}

struct DocumentStats: Equatable, Sendable {
    var words = 0
    var characters = 0
    /// Estimated reading time in minutes, at 200 words per minute.
    var readingMinutes = 0
}

struct RenderedDocument: Equatable, Sendable {
    var html = ""
    var outline: [OutlineItem] = []
    var stats = DocumentStats()
}

/// Pure functions that turn Markdown source into what the UI shows.
enum MarkdownRenderer {
    static let wordsPerMinute = 200

    static func render(_ source: String) -> RenderedDocument {
        let (body, lineOffset) = strippingFrontMatter(source)
        let document = Document(parsing: body)
        return RenderedDocument(
            html: HTMLRenderer.render(document),
            outline: outline(of: document, lineOffset: lineOffset),
            stats: stats(for: body)
        )
    }

    static func html(from source: String) -> String {
        render(source).html
    }

    static func outline(from source: String) -> [OutlineItem] {
        render(source).outline
    }

    static func stats(for text: String) -> DocumentStats {
        var words = 0
        text.enumerateSubstrings(
            in: text.startIndex..<text.endIndex,
            options: [.byWords, .substringNotRequired]
        ) { _, _, _, _ in
            words += 1
        }
        let minutes = words == 0 ? 0 : max(1, Int((Double(words) / Double(wordsPerMinute)).rounded(.up)))
        return DocumentStats(words: words, characters: text.count, readingMinutes: minutes)
    }

    /// Removes a leading YAML front matter block (`---` … `---`).
    /// Returns the remaining text and the number of lines that were removed.
    static func strippingFrontMatter(_ source: String) -> (body: String, removedLines: Int) {
        let normalized = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count > 2, isFence(lines[0]) else { return (source, 0) }
        guard let end = lines.dropFirst().firstIndex(where: isFence) else { return (source, 0) }
        lines.removeSubrange(0...end)
        return (lines.joined(separator: "\n"), end + 1)
    }

    private static func isFence(_ line: Substring) -> Bool {
        line.trimmingCharacters(in: .whitespacesAndNewlines) == "---"
    }

    private static func outline(of document: Document, lineOffset: Int) -> [OutlineItem] {
        var collector = HeadingCollector(lineOffset: lineOffset)
        collector.visit(document)
        return collector.items
    }
}

private struct HeadingCollector: MarkupWalker {
    let lineOffset: Int
    var items: [OutlineItem] = []

    mutating func visitHeading(_ heading: Heading) {
        items.append(
            OutlineItem(
                id: items.count,
                level: heading.level,
                title: Self.title(of: heading),
                line: (heading.range?.lowerBound.line ?? 1) + lineOffset
            )
        )
    }

    /// The heading's text without Markdown marks. `plainText` keeps the
    /// backticks around inline code, which do not belong in the sidebar.
    private static func title(of markup: Markup) -> String {
        switch markup {
        case let text as Text: text.string
        case let code as InlineCode: code.code
        case is SoftBreak, is LineBreak: " "
        default: markup.children.map(title(of:)).joined()
        }
    }
}
