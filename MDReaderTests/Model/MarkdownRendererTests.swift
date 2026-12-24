import Testing
@testable import MDReader

/// `MarkdownRenderer.render`: the HTML, outline and stats of a whole document.
struct MarkdownRendererTests {
    @Test func rendersHeading() {
        let rendered = MarkdownRenderer.render("# Hello")
        #expect(rendered.html.contains(">Hello</h1>"))
        #expect(rendered.outline.map(\.title) == ["Hello"])
    }

    @Test func emptySourceRendersNothing() {
        let rendered = MarkdownRenderer.render("")
        #expect(rendered.html.isEmpty)
        #expect(rendered.outline.isEmpty)
        #expect(rendered.stats == DocumentStats())
    }

    @Test func outlineListsHeadingsInOrderWithLevelsAndLines() {
        let source = """
        # Title

        Text.

        ## Section

        ### Detail
        """
        let outline = MarkdownRenderer.outline(from: source)
        #expect(outline == [
            OutlineItem(id: 0, level: 1, title: "Title", line: 1),
            OutlineItem(id: 1, level: 2, title: "Section", line: 5),
            OutlineItem(id: 2, level: 3, title: "Detail", line: 7),
        ])
    }

    @Test func outlineTitleDropsInlineFormatting() {
        let outline = MarkdownRenderer.outline(from: "# A **bold** and `code` title")
        #expect(outline.first?.title == "A bold and code title")
    }

    @Test func headingInsideCodeBlockIsNotInOutline() {
        let source = """
        ```
        # not a heading
        ```
        """
        #expect(MarkdownRenderer.outline(from: source).isEmpty)
    }

    @Test func outlineLinesCountFrontMatter() {
        let source = """
        ---
        title: Notes
        ---
        # Hello
        """
        let rendered = MarkdownRenderer.render(source)
        #expect(rendered.outline == [OutlineItem(id: 0, level: 1, title: "Hello", line: 4)])
        #expect(!rendered.html.contains("title: Notes"))
    }

    @Test func statsLeaveOutFrontMatter() {
        let source = """
        ---
        title: Notes
        ---
        one two
        """
        #expect(MarkdownRenderer.render(source).stats.words == 2)
    }

    @Test func outlineKeepsHeadingLevelsAndInlineCode() {
        let source = """
        # Top
        ### `Detail`
        ## Final
        """
        let outline = MarkdownRenderer.outline(from: source)
        #expect(outline.map(\.level) == [1, 3, 2])
        #expect(outline.map(\.title) == ["Top", "Detail", "Final"])
    }

    @Test func frontMatterWorksWithWindowsLineEndings() {
        let source = "---\r\n title: Notes\r\n---\r\n# Hello\r\nText"
        let rendered = MarkdownRenderer.render(source)
        #expect(rendered.outline == [OutlineItem(id: 0, level: 1, title: "Hello", line: 4)])
        #expect(rendered.stats.words == 2)
        #expect(!rendered.html.contains("title: Notes"))
    }

    @Test func blockQuoteHeadingIsIncludedInOutline() {
        let outline = MarkdownRenderer.outline(from: "> # Quoted heading")
        #expect(outline == [OutlineItem(id: 0, level: 1, title: "Quoted heading", line: 1)])
    }
}
