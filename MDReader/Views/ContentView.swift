import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Binding var document: MarkdownDocument
    let fileURL: URL?

    @State private var system = SystemAppearance.shared
    @AppStorage("readerTheme") private var theme: ReaderTheme = .auto
    @AppStorage("readerAutoLightTheme") private var autoLightTheme: ReaderTheme = .paper
    @AppStorage("readerAutoDarkTheme") private var autoDarkTheme: ReaderTheme = .night
    @AppStorage("readerFont") private var font: ReaderFont = .serif
    @AppStorage("readerTextSize") private var textSize = ReaderStyle.defaultSize
    @AppStorage("readerGradientLine") private var usesGradientLine = true
    @AppStorage("readerGlassBackground") private var usesGlassBackground = false
    @AppStorage("readerGlassTransparency") private var glassTransparency = PageBackground.defaultTransparency
    @AppStorage(SpeechController.keepAwakeKey) private var keepsAwake = true

    @State private var mode: ViewMode
    @State private var rendered = RenderedDocument()
    @State private var hasRendered = false
    @State private var activeHeading: OutlineItem.ID?
    @State private var showsAppearance = false
    @State private var showsSummary = false
    @State private var showsFind = false
    @State private var findText = ""
    @State private var findFailed = false
    @State private var editor = EditorController()
    @State private var preview = PreviewController()
    @State private var speech = SpeechController()

    init(document: Binding<MarkdownDocument>, fileURL: URL?) {
        _document = document
        self.fileURL = fileURL
        // A brand-new document has nothing to read yet, so start in the editor.
        _mode = State(initialValue: document.wrappedValue.text.isEmpty ? .edit : ViewMode.preferred)
    }

    /// The theme on screen: Auto turned into the one picked for the
    /// system's current mode.
    private var shownTheme: ReaderTheme {
        theme.resolved(systemIsDark: system.isDark, light: autoLightTheme, dark: autoDarkTheme)
    }

    private var style: ReaderStyle {
        ReaderStyle(
            palette: shownTheme.palette(for: .light),
            font: font,
            size: textSize,
            usesGradientLine: usesGradientLine,
            usesGlassBackground: usesGlassBackground
        )
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(outline: rendered.outline, activeHeading: activeHeading, fileURL: fileURL, onSelect: jump)
                .navigationSplitViewColumnWidth(min: 190, ideal: 240, max: 360)
        } detail: {
            content
                .background { PageBackground(palette: style.palette, isGlass: usesGlassBackground, transparency: glassTransparency) }
        }
        .frame(minWidth: 720, minHeight: 440)
        .navigationSubtitle(subtitle)
        .toolbar { toolbar }
        // Always explicit: handing the window back to the system with `nil`
        // leaves it in whatever appearance the last theme gave it.
        .preferredColorScheme(shownTheme.colorScheme)
        .tint(Color(hex: style.palette.accent))
        .background(WindowTabbing())
        .task(id: document.text) { await render() }
        .onChange(of: keepsAwake) { speech.updateWakeLock() }
        .onChange(of: mode) { _, newValue in
            ViewMode.preferred = newValue
            if !newValue.showsPreview {
                speech.stop()
                closeFind()
            }
        }
        .onDisappear { speech.stop() }
        .focusedSceneValue(\.documentContext, context)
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
        EditorView(text: $document.text, style: style, controller: editor) { line in
            // Without a preview to scroll, the cursor decides the current section.
            guard mode == .edit else { return }
            activeHeading = rendered.outline.last { $0.line <= line }?.id
        }
    }

    private var previewPane: some View {
        PreviewView(html: rendered.html, fileURL: fileURL, style: style, controller: preview) { section in
            activeHeading = section
        }
        .overlay(alignment: .topTrailing) {
            if showsFind {
                FindBar(text: $findText, notFound: findFailed, onFind: find, onClose: closeFind)
                    .padding(14)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if speech.isActive {
                SpeechBar(speech: speech)
                    .padding(.bottom, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: showsFind)
        .animation(.snappy(duration: 0.22), value: speech.isActive)
        .onChange(of: findText) { findFailed = false }
    }

    /// Shown under the window title, e.g. "1,240 words, 7 min read".
    private var subtitle: String {
        let stats = rendered.stats
        guard stats.words > 0 else { return "" }
        let words = stats.words == 1 ? "1 word" : "\(stats.words.formatted()) words"
        return "\(words), \(stats.readingMinutes) min read"
    }

    // MARK: Toolbar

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

        ToolbarItemGroup(placement: .primaryAction) {
            Button(
                speech.isActive ? "Stop Reading" : "Read Aloud",
                systemImage: speech.isActive ? "stop.fill" : "headphones"
            ) {
                toggleSpeech()
            }
            .help(speech.isActive ? "Stop reading aloud" : "Read the document aloud")

            Button("Summarize", systemImage: "sparkles") {
                showsSummary.toggle()
            }
            .help("Summarize with Apple Intelligence")
            .popover(isPresented: $showsSummary, arrowEdge: .bottom) {
                SummaryPopover(text: MarkdownRenderer.strippingFrontMatter(document.text).body)
            }

            Button("Appearance", systemImage: "textformat.size") {
                showsAppearance.toggle()
            }
            .help("Theme, typeface and text size")
            .popover(isPresented: $showsAppearance, arrowEdge: .bottom) {
                AppearancePopover(
                    theme: $theme,
                    autoLightTheme: $autoLightTheme,
                    autoDarkTheme: $autoDarkTheme,
                    font: $font,
                    size: $textSize,
                    usesGradientLine: $usesGradientLine,
                    usesGlassBackground: $usesGlassBackground,
                    glassTransparency: $glassTransparency,
                    keepsAwake: $keepsAwake,
                    palette: style.palette
                )
            }
        }
    }

    // MARK: Actions

    private var context: DocumentContext {
        DocumentContext(
            mode: $mode,
            editor: editor,
            isSpeaking: speech.isActive,
            find: showFind,
            findNext: { findAgain(backwards: false) },
            findPrevious: { findAgain(backwards: true) },
            print: { withPreview { preview.print() } },
            exportPDF: exportPDF,
            toggleSpeech: toggleSpeech,
            summarize: { showsSummary = true }
        )
    }

    private func jump(to item: OutlineItem) {
        activeHeading = item.id
        preview.scrollToHeading(item.id)
        editor.scrollToLine(item.line)
    }

    /// Runs `action` once the preview is on screen, switching to Read first
    /// when only the editor is showing.
    private func withPreview(_ action: @escaping () -> Void) {
        if mode.showsPreview, preview.isAvailable {
            action()
            return
        }
        mode = .read
        Task {
            // Give the web view a moment to appear and load the document.
            try? await Task.sleep(for: .milliseconds(600))
            action()
        }
    }

    private func toggleSpeech() {
        if speech.isActive {
            speech.stop()
        } else {
            withPreview {
                Task { await speech.start(in: preview) }
            }
        }
    }

    private func showFind() {
        if mode == .read {
            showsFind = true
        } else {
            editor.find(.showFindInterface)
        }
    }

    private func findAgain(backwards: Bool) {
        if mode == .read {
            showsFind = true
            find(backwards: backwards)
        } else {
            editor.find(backwards ? .previousMatch : .nextMatch)
        }
    }

    private func find(backwards: Bool) {
        guard !findText.isEmpty else { return }
        Task {
            findFailed = !(await preview.find(findText, backwards: backwards))
        }
    }

    private func closeFind() {
        guard showsFind else { return }
        showsFind = false
        findFailed = false
        preview.clearSelection()
    }

    private func exportPDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = (fileURL?.deletingPathExtension().lastPathComponent ?? "Untitled") + ".pdf"
        panel.directoryURL = fileURL?.deletingLastPathComponent()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        withPreview { preview.print(savingTo: url) }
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

/// Makes documents opened from the sidebar join this window as tabs.
private struct WindowTabbing: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            view?.window?.tabbingMode = .preferred
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        view.window?.tabbingMode = .preferred
    }
}
