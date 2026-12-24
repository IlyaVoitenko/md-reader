import Foundation
import NaturalLanguage

/// Finds sentences in a paragraph, for stepping back and forth while
/// reading aloud. Positions are UTF-16 offsets, as the speech synthesizer
/// reports them.
enum Sentences {
    /// Where each sentence of `text` starts. Always begins with 0 for
    /// text that is not empty.
    static func starts(in text: String) -> [Int] {
        // The language-aware tokenizer keeps "Dr. Smith" in one sentence,
        // which splitting on punctuation does not.
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        var starts: [Int] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            starts.append(text.utf16.distance(from: text.utf16.startIndex, to: range.lowerBound))
            return true
        }
        return starts
    }

    /// Start of the sentence that contains `location`.
    static func start(containing location: Int, in text: String) -> Int {
        starts(in: text).last { $0 <= location } ?? 0
    }

    /// Start of the sentence before the one that contains `location`,
    /// or `nil` when that one is the first.
    static func start(before location: Int, in text: String) -> Int? {
        let current = start(containing: location, in: text)
        return starts(in: text).last { $0 < current }
    }

    /// Start of the sentence after the one that contains `location`,
    /// or `nil` when that one is the last.
    static func start(after location: Int, in text: String) -> Int? {
        starts(in: text).first { $0 > location }
    }
}
