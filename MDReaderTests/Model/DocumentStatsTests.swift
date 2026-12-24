import Testing
@testable import MDReader

/// `MarkdownRenderer.stats(for:)`: words, characters and reading time.
struct DocumentStatsTests {
    @Test func emptyTextHasNoStats() {
        #expect(MarkdownRenderer.stats(for: "") == DocumentStats(words: 0, characters: 0, readingMinutes: 0))
    }

    @Test func countsWordsAndCharacters() {
        let stats = MarkdownRenderer.stats(for: "one two three")
        #expect(stats.words == 3)
        #expect(stats.characters == 13)
    }

    @Test func punctuationAndMarkupAreNotWords() {
        #expect(MarkdownRenderer.stats(for: "# Hello, world! — ok").words == 3)
    }

    @Test func countsWordsInOtherScripts() {
        #expect(MarkdownRenderer.stats(for: "Привіт, як справи").words == 3)
    }

    @Test func anyTextTakesAtLeastOneMinute() {
        #expect(MarkdownRenderer.stats(for: "word").readingMinutes == 1)
    }

    @Test(arguments: [(200, 1), (201, 2), (400, 2), (1000, 5)])
    func readingTimeRoundsUp(words: Int, minutes: Int) {
        let text = Array(repeating: "word", count: words).joined(separator: " ")
        let stats = MarkdownRenderer.stats(for: text)
        #expect(stats.words == words)
        #expect(stats.readingMinutes == minutes)
    }

    @Test func emojiCharactersCountWithoutBecomingWords() {
        let stats = MarkdownRenderer.stats(for: "Hello 👋")
        #expect(stats.words == 1)
        #expect(stats.characters == 7)
    }

    @Test func whitespaceDoesNotChangeTheCharacterCount() {
        let text = "one\n\ntwo"
        #expect(MarkdownRenderer.stats(for: text).characters == text.count)
    }
}
