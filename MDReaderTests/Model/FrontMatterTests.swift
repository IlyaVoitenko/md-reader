import Testing
@testable import MDReader

/// `MarkdownRenderer.strippingFrontMatter`.
struct FrontMatterTests {
    @Test func removesLeadingBlock() {
        let result = MarkdownRenderer.strippingFrontMatter("---\ntitle: x\ntags: a\n---\n# Hi\n")
        #expect(result.body == "# Hi\n")
        #expect(result.removedLines == 4)
    }

    @Test func leavesTextWithoutFrontMatterAlone() {
        let source = "# Hi\n\nText"
        let result = MarkdownRenderer.strippingFrontMatter(source)
        #expect(result.body == source)
        #expect(result.removedLines == 0)
    }

    @Test func leavesUnclosedBlockAlone() {
        let source = "---\ntitle: x\n# Hi"
        let result = MarkdownRenderer.strippingFrontMatter(source)
        #expect(result.body == source)
        #expect(result.removedLines == 0)
    }

    @Test func fenceMustBeTheFirstLine() {
        let source = "Intro\n---\ntitle: x\n---\n"
        #expect(MarkdownRenderer.strippingFrontMatter(source).body == source)
    }

    @Test func fenceMayHaveSpacesAround() {
        let result = MarkdownRenderer.strippingFrontMatter("--- \ntitle: x\n  ---\nBody")
        #expect(result.body == "Body")
        #expect(result.removedLines == 3)
    }

    @Test func emptyBlockIsRemoved() {
        let result = MarkdownRenderer.strippingFrontMatter("---\n---\nBody")
        #expect(result.body == "Body")
        #expect(result.removedLines == 2)
    }
}
