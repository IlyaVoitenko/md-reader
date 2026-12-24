import Foundation
import Testing
import UniformTypeIdentifiers
@testable import MDReader

/// Reading file contents into a `MarkdownDocument`.
struct MarkdownDocumentTests {
    @Test func newDocumentIsEmpty() {
        #expect(MarkdownDocument().text.isEmpty)
    }

    @Test func decodesUTF8() {
        let text = "# Привіт 👋"
        #expect(MarkdownDocument.decode(Data(text.utf8)) == text)
    }

    @Test func decodesUTF16() throws {
        let text = "# Привіт"
        let data = try #require(text.data(using: .utf16))
        #expect(MarkdownDocument.decode(data) == text)
    }

    @Test func decodesLatin1() throws {
        let text = "Crème brûlée, déjà vu"
        let data = try #require(text.data(using: .isoLatin1))
        #expect(MarkdownDocument.decode(data) == text)
    }

    /// Almost any bytes are valid UTF-16, so it must not be guessed.
    @Test func latin1WithEvenLengthIsNotTakenForUTF16() throws {
        let data = try #require("café".data(using: .isoLatin1))
        #expect(MarkdownDocument.decode(data) == "café")
    }

    @Test func decodesEmptyData() {
        #expect(MarkdownDocument.decode(Data()) == "")
    }

    @Test func opensMarkdownAndPlainText() {
        #expect(MarkdownDocument.readableContentTypes == [.markdown, .plainText])
        #expect(MarkdownDocument.writableContentTypes == [.markdown, .plainText])
    }

    @Test func markdownTypeCoversMdFiles() {
        #expect(UTType.markdown.identifier == "net.daringfireball.markdown")
        #expect(UTType(filenameExtension: "md")?.conforms(to: .markdown) == true)
    }
}
