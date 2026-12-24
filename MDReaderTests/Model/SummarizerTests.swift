import Testing
@testable import MDReader

/// `Summarizer.split`: cutting a document into pieces the model can read.
/// The model itself is not called here.
struct SummarizerTests {
    private func paragraph(_ length: Int, _ character: Character = "a") -> String {
        String(repeating: character, count: length)
    }

    @Test func shortTextIsOneChunk() {
        let text = "First paragraph.\n\nSecond paragraph."
        #expect(Summarizer.split(text) == [text])
    }

    @Test func emptyTextHasNoChunks() {
        #expect(Summarizer.split("").isEmpty)
        #expect(Summarizer.split(" \n\n \n").isEmpty)
    }

    @Test func splitsBetweenParagraphs() {
        let first = paragraph(3000, "a")
        let second = paragraph(3000, "b")
        #expect(Summarizer.split(first + "\n\n" + second) == [first, second])
    }

    @Test func keepsParagraphsTogetherWhileTheyFit() {
        let first = paragraph(2000, "a")
        let second = paragraph(2000, "b")
        let third = paragraph(2000, "c")
        let chunks = Summarizer.split([first, second, third].joined(separator: "\n\n"))
        #expect(chunks == [first + "\n\n" + second, third])
    }

    @Test func cutsAParagraphLongerThanAChunk() {
        let chunks = Summarizer.split(paragraph(Summarizer.chunkLength * 2 + 10))
        #expect(chunks.map(\.count) == [Summarizer.chunkLength, Summarizer.chunkLength, 10])
    }

    @Test func noChunkIsLongerThanTheLimit() {
        let text = (0..<12).map { _ in paragraph(1700) }.joined(separator: "\n\n")
        for chunk in Summarizer.split(text) {
            #expect(chunk.count <= Summarizer.chunkLength)
        }
    }

    @Test func stopsAtTheMaximumNumberOfChunks() {
        let text = paragraph(Summarizer.chunkLength * (Summarizer.maximumChunks + 4))
        #expect(Summarizer.split(text).count == Summarizer.maximumChunks)
    }

    @Test func exactChunkLengthIsNotSplitAgain() {
        let text = paragraph(Summarizer.chunkLength)
        #expect(Summarizer.split(text) == [text])
    }

    @Test func paragraphAtTheBoundaryFormsItsOwnChunk() {
        let first = paragraph(Summarizer.chunkLength)
        let second = "second"
        #expect(Summarizer.split(first + "\n\n" + second) == [first, second])
    }
}
