import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Summarizes a document with the on-device Apple Intelligence model.
enum Summarizer {
    /// The model reads a limited amount of text at once, so long documents
    /// are summarized in parts and the parts are then combined.
    static let chunkLength = 5000
    static let maximumChunks = 8

    /// Why summaries cannot be made on this Mac, or `nil` when they can.
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return nil
            case .unavailable(.deviceNotEligible):
                return "This Mac does not support Apple Intelligence."
            case .unavailable(.appleIntelligenceNotEnabled):
                return "Turn on Apple Intelligence in System Settings to summarize documents."
            case .unavailable(.modelNotReady):
                return "The Apple Intelligence model is still downloading. Try again in a few minutes."
            default:
                return "Apple Intelligence is not available right now."
            }
        }
        #endif
        return "Summaries need macOS 26 or later with Apple Intelligence."
    }

    static func summarize(_ text: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let chunks = split(text)
            guard chunks.count > 1 else {
                return try await respond(
                    instructions: "You summarize documents. Reply with three to five short bullet points, "
                        + "each starting with \"- \". Write in the same language as the document. "
                        + "Do not add a heading or closing remark.",
                    prompt: "Summarize this document:\n\n\(chunks.first ?? text)"
                )
            }

            var notes: [String] = []
            for chunk in chunks {
                try Task.checkCancellation()
                notes.append(
                    try await respond(
                        instructions: "You summarize one part of a longer document in two or three sentences. "
                            + "Write in the same language as the text.",
                        prompt: "Summarize this part:\n\n\(chunk)"
                    )
                )
            }
            return try await respond(
                instructions: "You combine notes about the parts of one document into a summary. "
                    + "Reply with three to six short bullet points, each starting with \"- \". "
                    + "Write in the same language as the notes. Do not add a heading or closing remark.",
                prompt: "Notes, in order:\n\n\(notes.joined(separator: "\n\n"))"
            )
        }
        #endif
        throw CocoaError(.featureUnsupported)
    }

    /// Splits text on paragraph boundaries into pieces the model can read.
    static func split(_ text: String) -> [String] {
        var chunks: [String] = []
        var current = ""
        for paragraph in text.components(separatedBy: "\n\n") {
            if !current.isEmpty, current.count + paragraph.count > chunkLength {
                chunks.append(current)
                current = ""
            }
            current += current.isEmpty ? paragraph : "\n\n" + paragraph
            while current.count > chunkLength {
                chunks.append(String(current.prefix(chunkLength)))
                current = String(current.dropFirst(chunkLength))
            }
        }
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            chunks.append(current)
        }
        return Array(chunks.prefix(maximumChunks))
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private static func respond(instructions: String, prompt: String) async throws -> String {
        let session = LanguageModelSession(instructions: instructions)
        return try await session.respond(to: prompt).content
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    #endif
}
