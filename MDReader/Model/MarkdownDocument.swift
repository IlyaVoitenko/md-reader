import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Markdown is declared by the system on current macOS; the app also imports
    /// the declaration in Info.plist so `.md` files resolve on older systems.
    static let markdown = UTType(importedAs: "net.daringfireball.markdown")
}

/// A plain-text Markdown file.
struct MarkdownDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.markdown, .plainText] }
    static var writableContentTypes: [UTType] { [.markdown, .plainText] }

    var text: String

    init(text: String = "") {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard let text = Self.decode(data) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }

    /// Decodes file contents as UTF-8, falling back to UTF-16 and Latin-1.
    ///
    /// UTF-16 is tried only for data that starts with a byte order mark:
    /// almost any bytes decode as UTF-16, so without the mark a Latin-1
    /// file would come out as unrelated characters.
    static func decode(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        let mark = Array(data.prefix(2))
        if mark == [0xFF, 0xFE] || mark == [0xFE, 0xFF],
           let text = String(data: data, encoding: .utf16) {
            return text
        }
        return String(data: data, encoding: .isoLatin1)
    }
}
