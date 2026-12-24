import Testing
@testable import MDReader

/// Sentence boundaries used by the back and forward buttons of read aloud.
struct SentencesTests {
    private let text = "First one. Second one! Third?"
    //                  0          11          23

    @Test func findsWhereSentencesStart() {
        #expect(Sentences.starts(in: text) == [0, 11, 23])
    }

    @Test func emptyTextHasNoSentences() {
        #expect(Sentences.starts(in: "").isEmpty)
    }

    @Test func textWithoutPunctuationIsOneSentence() {
        #expect(Sentences.starts(in: "just a heading") == [0])
    }

    @Test func abbreviationDoesNotEndASentence() {
        #expect(Sentences.starts(in: "Dr. Smith arrived. He sat.") == [0, 19])
    }

    @Test(arguments: [(0, 0), (5, 0), (11, 11), (15, 11), (28, 23)])
    func startOfTheSentenceAtALocation(location: Int, expected: Int) {
        #expect(Sentences.start(containing: location, in: text) == expected)
    }

    @Test func previousSentence() {
        #expect(Sentences.start(before: 25, in: text) == 11)
        #expect(Sentences.start(before: 11, in: text) == 0)
    }

    @Test func firstSentenceHasNoPrevious() {
        #expect(Sentences.start(before: 4, in: text) == nil)
    }

    @Test func nextSentence() {
        #expect(Sentences.start(after: 0, in: text) == 11)
        #expect(Sentences.start(after: 14, in: text) == 23)
    }

    @Test func lastSentenceHasNoNext() {
        #expect(Sentences.start(after: 23, in: text) == nil)
    }

    /// The synthesizer counts in UTF-16 units, where an emoji takes two.
    @Test func countsInUTF16() {
        #expect(Sentences.starts(in: "Hi 👋. Bye.") == [0, 7])
    }

    @Test func worksInOtherLanguages() {
        #expect(Sentences.starts(in: "Привіт. Як справи?") == [0, 8])
    }

    @Test func locationPastTheLastSentenceStaysAtTheLastStart() {
        #expect(Sentences.start(containing: 999, in: text) == 23)
    }

    @Test func nextAfterTheMiddleOfTheLastSentenceHasNoNext() {
        #expect(Sentences.start(after: 25, in: text) == nil)
    }

    @Test func punctuationOnlyTextUsesOneSentence() {
        #expect(Sentences.starts(in: "...") == [0])
    }
}
