import Testing
@testable import MDReader

/// The HTML written for each kind of Markdown element.
struct HTMLRendererTests {
    private func html(_ source: String) -> String {
        MarkdownRenderer.html(from: source)
    }

    // MARK: Escaping

    @Test func escapesSpecialCharacters() {
        #expect(HTMLRenderer.escape(#"a < b & c > "d""#) == "a &lt; b &amp; c &gt; &quot;d&quot;")
    }

    @Test func escapesTextInParagraphs() {
        #expect(html(#"1 \< 2 & 3"#) == "<p>1 &lt; 2 &amp; 3</p>\n")
    }

    @Test func escapesCode() {
        #expect(html("`<b>`") == "<p><code>&lt;b&gt;</code></p>\n")
        #expect(html("```\n<script>alert(1)</script>\n```").contains("&lt;script&gt;alert(1)&lt;/script&gt;"))
    }

    @Test func escapesLinkDestinations() {
        #expect(html(#"[x](<https://a.b/?q="1"&r=2>)"#).contains(#"href="https://a.b/?q=&quot;1&quot;&amp;r=2""#))
    }

    @Test func rawHTMLIsPassedThrough() {
        #expect(html("<div class=\"note\">hi</div>").contains("<div class=\"note\">hi</div>"))
    }

    // MARK: Headings

    @Test(arguments: [
        ("Hello, World!", "hello-world"),
        ("  Two   spaces  ", "two-spaces"),
        ("snake_case and kebab-case", "snake_case-and-kebab-case"),
        ("Привіт Світ", "привіт-світ"),
        ("Version 2.0", "version-20"),
        ("!!!", ""),
    ])
    func slug(title: String, expected: String) {
        #expect(HTMLRenderer.slug(for: title) == expected)
    }

    @Test func headingHasAnchorAndIndex() {
        #expect(html("## Getting Started") == "<h2 id=\"getting-started\" data-index=\"0\">Getting Started</h2>\n")
    }

    @Test func repeatedHeadingsGetNumberedAnchors() {
        let result = html("# Intro\n\n## Intro\n\n## Intro")
        #expect(result.contains("<h1 id=\"intro\" data-index=\"0\">"))
        #expect(result.contains("<h2 id=\"intro-1\" data-index=\"1\">"))
        #expect(result.contains("<h2 id=\"intro-2\" data-index=\"2\">"))
    }

    // MARK: Inline formatting

    @Test func inlineFormatting() {
        #expect(html("**b** *i* ~~s~~") == "<p><strong>b</strong> <em>i</em> <del>s</del></p>\n")
    }

    @Test func nestedInlineFormatting() {
        #expect(html("***bold and italic***") == "<p><em><strong>bold and italic</strong></em></p>\n")
    }

    @Test func inlineCodeEscapesItsContents() {
        #expect(html("`<&>\"`") == "<p><code>&lt;&amp;&gt;&quot;</code></p>\n")
    }

    @Test func softLineBreakKeepsTheSourceLineBreak() {
        #expect(html("one\ntwo") == "<p>one\ntwo</p>\n")
    }

    @Test func link() {
        #expect(html("[Guide](https://example.com)") == "<p><a href=\"https://example.com\">Guide</a></p>\n")
    }

    @Test func image() {
        #expect(html("![A cat](cat.png \"Tom\")") == "<p><img alt=\"A cat\" src=\"cat.png\" title=\"Tom\"></p>\n")
    }

    @Test func hardLineBreak() {
        #expect(html("one  \ntwo") == "<p>one<br>\ntwo</p>\n")
    }

    // MARK: Blocks

    @Test func codeBlockKeepsItsLanguage() {
        #expect(html("```Swift\nlet a = 1\n```") == "<pre data-lang=\"swift\"><code>let a = 1\n</code></pre>\n")
    }

    @Test func codeBlockLanguageStopsAtExtraInfo() {
        #expect(html("```js {1,3}\nx\n```").contains("<pre data-lang=\"js\">"))
    }

    @Test func codeBlockWithoutLanguage() {
        #expect(html("```\nx\n```") == "<pre><code>x\n</code></pre>\n")
    }

    @Test func blockQuote() {
        #expect(html("> quoted") == "<blockquote>\n<p>quoted</p>\n</blockquote>\n")
    }

    @Test func thematicBreak() {
        #expect(html("---") == "<hr>\n")
    }

    // MARK: Lists

    @Test func unorderedList() {
        #expect(html("- a\n- b") == "<ul>\n<li><p>a</p>\n</li>\n<li><p>b</p>\n</li>\n</ul>\n")
    }

    @Test func orderedListStartsAtOneWithoutAttribute() {
        #expect(html("1. a\n2. b").hasPrefix("<ol>\n"))
    }

    @Test func orderedListKeepsItsStart() {
        #expect(html("5. a\n6. b").hasPrefix("<ol start=\"5\">\n"))
    }

    @Test func taskList() {
        let result = html("- [ ] open\n- [x] done")
        #expect(result.contains("<li class=\"task\"><span class=\"box\"></span><p>open</p>"))
        #expect(result.contains("<li class=\"task\"><span class=\"box checked\"></span><p>done</p>"))
    }

    // MARK: Tables

    @Test func tableWithAlignment() {
        let source = """
        | Left | Center | Right | Plain |
        |:-----|:------:|------:|-------|
        | a    | b      | c     | d     |
        """
        let result = html(source)
        #expect(result.hasPrefix("<div class=\"table-wrap\"><table>\n<thead>\n"))
        #expect(result.contains("<th style=\"text-align:left\">Left</th>"))
        #expect(result.contains("<th style=\"text-align:center\">Center</th>"))
        #expect(result.contains("<th style=\"text-align:right\">Right</th>"))
        #expect(result.contains("<th>Plain</th>"))
        #expect(result.contains("<td style=\"text-align:right\">c</td><td>d</td></tr>"))
        #expect(result.hasSuffix("</tbody>\n</table></div>\n"))
    }
}
