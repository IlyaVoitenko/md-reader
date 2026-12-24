import SwiftUI

struct ContentView: View {
    @Binding var document: MarkdownDocument
    let fileURL: URL?

    @State private var mode: ViewMode
    @State private var rendered = RenderedDocument()
    @State private var hasRendered = false
    @State private var editor = EditorController()
    @State private var preview = PreviewController()

    init(document: Binding<MarkdownDocument>, fileURL: URL?) {
        _document = document
        self.fileURL = fileURL
        // A brand-new document has nothing to read yet, so start in the editor.
        _mode = State(initialValue: document.wrappedValue.text.isEmpty ? .edit : ViewMode.preferred)
    }

    var body: some View {
        NavigationSplitView {
            OutlineView(items: rendered.outline, onSelect: jump)
                .navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 340)
        } detail: {
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    StatusBar(stats: rendered.stats)
                }
        }
        .frame(minWidth: 680, minHeight: 420)
        .toolbar { toolbar }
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
        EditorView(text: $document.text, controller: editor)
    }

    private var previewPane: some View {
        PreviewView(html: rendered.html, fileURL: fileURL, controller: preview)
            .background(Color(nsColor: .textBackgroundColor))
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

        ToolbarItemGroup(placement: .primaryAction) {
            Button("Bold", systemImage: "bold") { editor.bold() }
                .help("Bold")
                .disabled(!mode.showsEditor)
            Button("Italic", systemImage: "italic") { editor.italic() }
                .help("Italic")
                .disabled(!mode.showsEditor)
            Button("Link", systemImage: "link") { editor.link() }
                .help("Insert Link")
                .disabled(!mode.showsEditor)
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
