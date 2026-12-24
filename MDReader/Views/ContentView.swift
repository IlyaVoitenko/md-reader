import SwiftUI

struct ContentView: View {
    @Binding var document: MarkdownDocument
    let fileURL: URL?

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("readerTheme") private var theme: ReaderTheme = .auto
    @AppStorage("readerFont") private var font: ReaderFont = .serif
    @AppStorage("readerTextSize") private var textSize = ReaderStyle.defaultSize

    @State private var mode: ViewMode
    @State private var rendered = RenderedDocument()
    @State private var hasRendered = false
    @State private var showsAppearance = false
    @State private var editor = EditorController()
    @State private var preview = PreviewController()

    init(document: Binding<MarkdownDocument>, fileURL: URL?) {
        _document = document
        self.fileURL = fileURL
        // A brand-new document has nothing to read yet, so start in the editor.
        _mode = State(initialValue: document.wrappedValue.text.isEmpty ? .edit : ViewMode.preferred)
    }

    private var style: ReaderStyle {
        ReaderStyle(palette: theme.palette(for: colorScheme), font: font, size: textSize)
    }

    var body: some View {
        NavigationSplitView {
            OutlineView(items: rendered.outline, onSelect: jump)
                .navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 340)
        } detail: {
            content
                .background(Color(hex: style.palette.background))
        }
        .frame(minWidth: 680, minHeight: 420)
        .navigationSubtitle(subtitle)
        .toolbar { toolbar }
        .preferredColorScheme(theme.colorScheme)
        .task(id: document.text) { await render() }
        .onChange(of: mode) { _, newValue in
            ViewMode.preferred = newValue
        }
        .focusedSceneValue(\.documentContext, DocumentContext(mode: $mode, editor: editor))
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .read:
            previewPane
        case .edit:
            editorPane
        case .split:
            HSplitView {
                editorPane.frame(minWidth: 280)
                previewPane.frame(minWidth: 280)
            }
        }
    }

    private var editorPane: some View {
        EditorView(text: $document.text, style: style, controller: editor)
    }

    private var previewPane: some View {
        PreviewView(html: rendered.html, fileURL: fileURL, style: style, controller: preview)
    }

    /// Shown under the window title, e.g. "1,240 words, 7 min read".
    private var subtitle: String {
        let stats = rendered.stats
        guard stats.words > 0 else { return "" }
        let words = stats.words == 1 ? "1 word" : "\(stats.words.formatted()) words"
        return "\(words), \(stats.readingMinutes) min read"
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("View Mode", selection: $mode) {
                ForEach(ViewMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol)
                        .help(mode.title)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelStyle(.iconOnly)
            .help("Switch between reading, split and editing")
        }

        if mode.showsEditor {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Bold", systemImage: "bold") { editor.bold() }
                    .help("Bold")
                Button("Italic", systemImage: "italic") { editor.italic() }
                    .help("Italic")
                Button("Link", systemImage: "link") { editor.link() }
                    .help("Insert Link")
            }
        }

        ToolbarItem(placement: .primaryAction) {
            Button("Appearance", systemImage: "textformat.size") {
                showsAppearance.toggle()
            }
            .help("Theme, typeface and text size")
            .popover(isPresented: $showsAppearance, arrowEdge: .bottom) {
                AppearancePopover(theme: $theme, font: $font, size: $textSize)
            }
        }
    }

    private func jump(to item: OutlineItem) {
        preview.scrollToHeading(item.id)
        editor.scrollToLine(item.line)
    }

    /// Re-renders after edits. The first render is immediate; later ones are
    /// debounced so typing in a large document stays smooth.
    private func render() async {
        let text = document.text
        if hasRendered {
            try? await Task.sleep(for: .milliseconds(120))
            if Task.isCancelled { return }
        }
        let result = await Task.detached(priority: .userInitiated) {
            MarkdownRenderer.render(text)
        }.value
        if Task.isCancelled { return }
        rendered = result
        hasRendered = true
    }
}
