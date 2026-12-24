import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What menu commands need from the frontmost document window.
struct DocumentContext {
    let mode: Binding<ViewMode>
    let editor: EditorController
    let isSpeaking: Bool
    let find: () -> Void
    let findNext: () -> Void
    let findPrevious: () -> Void
    let print: () -> Void
    let exportPDF: () -> Void
    let toggleSpeech: () -> Void
    let summarize: () -> Void
}

extension FocusedValues {
    @Entry var documentContext: DocumentContext?
}

struct AppCommands: Commands {
    @FocusedValue(\.documentContext) private var context

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Make Default Markdown App…") {
                DefaultAppRegistration.makeDefault()
            }
        }

        CommandGroup(replacing: .importExport) {
            Button("Export as PDF…") { context?.exportPDF() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(context == nil)
        }

        CommandGroup(replacing: .printItem) {
            Button("Print…") { context?.print() }
                .keyboardShortcut("p")
                .disabled(context == nil)
        }

        CommandGroup(after: .textEditing) {
            Divider()
            Button("Find…") { context?.find() }
                .keyboardShortcut("f")
            Button("Find Next") { context?.findNext() }
                .keyboardShortcut("g")
            Button("Find Previous") { context?.findPrevious() }
                .keyboardShortcut("g", modifiers: [.command, .shift])
        }

        CommandGroup(before: .toolbar) {
            ForEach(Array(ViewMode.allCases.enumerated()), id: \.element) { index, mode in
                Button(mode.title) {
                    context?.mode.wrappedValue = mode
                }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
            .disabled(context == nil)
            Divider()
            Button(context?.isSpeaking == true ? "Stop Reading Aloud" : "Read Aloud") {
                context?.toggleSpeech()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(context == nil)
            Button("Summarize") { context?.summarize() }
                .disabled(context == nil)
            Divider()
        }

        CommandMenu("Format") {
            Group {
                Button("Bold") { context?.editor.bold() }
                    .keyboardShortcut("b")
                Button("Italic") { context?.editor.italic() }
                    .keyboardShortcut("i")
                Button("Strikethrough") { context?.editor.strikethrough() }
                    .keyboardShortcut("x", modifiers: [.command, .shift])
                Button("Inline Code") { context?.editor.inlineCode() }
                    .keyboardShortcut("e")
                Divider()
                Button("Link") { context?.editor.link() }
                    .keyboardShortcut("k")
            }
            .disabled(context?.mode.wrappedValue.showsEditor != true)
        }
    }
}

enum DefaultAppRegistration {
    /// Asks macOS to open `.md` files with this app from now on.
    static func makeDefault() {
        NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: .markdown) { error in
            DispatchQueue.main.async {
                let alert = NSAlert()
                if let error {
                    alert.alertStyle = .warning
                    alert.messageText = "Couldn’t Change the Default App"
                    alert.informativeText = error.localizedDescription
                } else {
                    alert.messageText = "MD Reader Is Now the Default"
                    alert.informativeText = "Markdown files will open in MD Reader."
                }
                alert.runModal()
            }
        }
    }
}
