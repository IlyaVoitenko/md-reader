import Testing
@testable import MDReader

// Starting point for the test suite. `MarkdownRenderer` is pure and is the
// easiest place to begin: `render`, `stats(for:)`, `strippingFrontMatter`.
struct MarkdownRendererTests {
    @Test func rendersHeading() {
        let rendered = MarkdownRenderer.render("# Hello")
        #expect(rendered.html.contains("<h1>Hello</h1>"))
        #expect(rendered.outline.map(\.title) == ["Hello"])
    }
}
