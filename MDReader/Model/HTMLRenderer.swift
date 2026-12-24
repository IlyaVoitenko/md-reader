import Foundation
import Markdown

/// Turns a parsed Markdown tree into HTML for the preview.
///
/// Text, code and attribute values are escaped. Raw HTML written in the
/// document is passed through as is; the preview never runs its scripts.
struct HTMLRenderer: MarkupVisitor {
    typealias Result = String

    private var headingIndex = 0
    private var slugCounts: [String: Int] = [:]

    static func render(_ document: Document) -> String {
        var renderer = HTMLRenderer()
        return renderer.visit(document)
    }

    static func escape(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            default: result.append(character)
            }
        }
        return result
    }

    /// GitHub-style anchor for a heading: lowercased, punctuation removed,
    /// spaces turned into hyphens.
    static func slug(for title: String) -> String {
        let kept = title.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || $0 == " " || $0 == "-" || $0 == "_"
        }
        return String(String.UnicodeScalarView(kept))
            .split(separator: " ")
            .joined(separator: "-")
    }

    // MARK: Blocks

    mutating func defaultVisit(_ markup: Markup) -> String {
        children(of: markup)
    }

    private mutating func children(of markup: Markup) -> String {
        var result = ""
        for child in markup.children {
            result += visit(child)
        }
        return result
    }

    mutating func visitHeading(_ heading: Heading) -> String {
        var slug = Self.slug(for: heading.plainText)
        let count = slugCounts[slug, default: 0]
        slugCounts[slug] = count + 1
        if count > 0 { slug += "-\(count)" }

        let index = headingIndex
        headingIndex += 1
        let tag = "h\(heading.level)"
        return "<\(tag) id=\"\(Self.escape(slug))\" data-index=\"\(index)\">\(children(of: heading))</\(tag)>\n"
    }

    mutating func visitParagraph(_ paragraph: Paragraph) -> String {
        "<p>\(children(of: paragraph))</p>\n"
    }

    mutating func visitBlockQuote(_ blockQuote: BlockQuote) -> String {
        "<blockquote>\n\(children(of: blockQuote))</blockquote>\n"
    }

    mutating func visitCodeBlock(_ codeBlock: CodeBlock) -> String {
        let language = codeBlock.language?
            .split(whereSeparator: { $0 == " " || $0 == "," || $0 == "{" })
            .first
            .map { Self.escape(String($0).lowercased()) }
        let attribute = language.map { " data-lang=\"\($0)\"" } ?? ""
        return "<pre\(attribute)><code>\(Self.escape(codeBlock.code))</code></pre>\n"
    }

    mutating func visitThematicBreak(_ thematicBreak: ThematicBreak) -> String {
        "<hr>\n"
    }

    mutating func visitHTMLBlock(_ html: HTMLBlock) -> String {
        html.rawHTML
    }

    mutating func visitUnorderedList(_ unorderedList: UnorderedList) -> String {
        "<ul>\n\(children(of: unorderedList))</ul>\n"
    }

    mutating func visitOrderedList(_ orderedList: OrderedList) -> String {
        let start = orderedList.startIndex == 1 ? "" : " start=\"\(orderedList.startIndex)\""
        return "<ol\(start)>\n\(children(of: orderedList))</ol>\n"
    }

    mutating func visitListItem(_ listItem: ListItem) -> String {
        guard let checkbox = listItem.checkbox else {
            return "<li>\(children(of: listItem))</li>\n"
        }
        let state = checkbox == .checked ? " checked" : ""
        return "<li class=\"task\"><span class=\"box\(state)\"></span>\(children(of: listItem))</li>\n"
    }

    // MARK: Tables

    mutating func visitTable(_ table: Table) -> String {
        let alignments = table.columnAlignments
        var html = "<div class=\"table-wrap\"><table>\n<thead>\n"
        html += row(Array(table.head.cells), tag: "th", alignments: alignments)
        html += "</thead>\n<tbody>\n"
        for tableRow in table.body.rows {
            html += row(Array(tableRow.cells), tag: "td", alignments: alignments)
        }
        return html + "</tbody>\n</table></div>\n"
    }

    private mutating func row(_ cells: [Table.Cell], tag: String, alignments: [Table.ColumnAlignment?]) -> String {
        var html = "<tr>"
        for (column, cell) in cells.enumerated() where cell.colspan > 0 && cell.rowspan > 0 {
            var attributes = ""
            if column < alignments.count, let alignment = alignments[column] {
                switch alignment {
                case .left: attributes += " style=\"text-align:left\""
                case .center: attributes += " style=\"text-align:center\""
                case .right: attributes += " style=\"text-align:right\""
                }
            }
            if cell.colspan > 1 { attributes += " colspan=\"\(cell.colspan)\"" }
            if cell.rowspan > 1 { attributes += " rowspan=\"\(cell.rowspan)\"" }
            html += "<\(tag)\(attributes)>\(children(of: cell))</\(tag)>"
        }
        return html + "</tr>\n"
    }

    // MARK: Inlines

    mutating func visitText(_ text: Text) -> String {
        Self.escape(text.string)
    }

    mutating func visitEmphasis(_ emphasis: Emphasis) -> String {
        "<em>\(children(of: emphasis))</em>"
    }

    mutating func visitStrong(_ strong: Strong) -> String {
        "<strong>\(children(of: strong))</strong>"
    }

    mutating func visitStrikethrough(_ strikethrough: Strikethrough) -> String {
        "<del>\(children(of: strikethrough))</del>"
    }

    mutating func visitInlineCode(_ inlineCode: InlineCode) -> String {
        "<code>\(Self.escape(inlineCode.code))</code>"
    }

    mutating func visitSymbolLink(_ symbolLink: SymbolLink) -> String {
        "<code>\(Self.escape(symbolLink.destination ?? ""))</code>"
    }

    mutating func visitLink(_ link: Link) -> String {
        let href = link.destination.map { " href=\"\(Self.escape($0))\"" } ?? ""
        return "<a\(href)>\(children(of: link))</a>"
    }

    mutating func visitImage(_ image: Image) -> String {
        var attributes = " alt=\"\(Self.escape(image.plainText))\""
        if let source = image.source, !source.isEmpty {
            attributes += " src=\"\(Self.escape(source))\""
        }
        if let title = image.title, !title.isEmpty {
            attributes += " title=\"\(Self.escape(title))\""
        }
        return "<img\(attributes)>"
    }

    mutating func visitInlineHTML(_ inlineHTML: InlineHTML) -> String {
        inlineHTML.rawHTML
    }

    mutating func visitLineBreak(_ lineBreak: LineBreak) -> String {
        "<br>\n"
    }

    mutating func visitSoftBreak(_ softBreak: SoftBreak) -> String {
        "\n"
    }
}
