# MD Reader

A small native macOS app for reading and editing Markdown files. It opens `.md` files in a clean reading view instead of sending them to Xcode or a code editor.

## Features

- **Three modes**: Read, Split (editor and live preview side by side) and Edit. Switch with `⌘1`, `⌘2`, `⌘3`.
- **Book-like reading view**: serif type in a narrow column, heading levels hung in the margin, a reading-progress line along the top.
- **Reading settings** (the `Aa` button): five themes (Paper, Sepia, Mist, Dusk, Night) or Auto, which follows the Mac's Light or Dark Mode with a theme you pick for each, serif, sans or mono type, text size, a solid or Liquid Glass page background with adjustable transparency, and a gradient or plain line under the word being read aloud.
- **GitHub-flavored Markdown**: tables, task lists, strikethrough and fenced code blocks with basic syntax coloring. YAML front matter is hidden in the preview.
- **Read aloud**: the system voice reads the document from where you are. The paragraph being read is marked and a thin line follows the current word; pause, step back or forward a sentence or a paragraph, change speed. The Mac stays awake while it reads; this can be turned off in the reading settings.
- **Summarize**: a short summary made on-device with Apple Intelligence (macOS 26 or later, Apple Intelligence turned on).
- **Sidebar**: the document's headings with the current section marked, the other Markdown files in the same folder, or the documents you opened lately. Files open as tabs.
- **Find** `⌘F` in the reading view and in the editor.
- **Print** `⌘P` and **Export as PDF** `⇧⌘E`, paginated, black on white whatever the theme.
- **Editor with Markdown coloring**: bold `⌘B`, italic `⌘I`, inline code `⌘E`, strikethrough `⇧⌘X`, link `⌘K`, undo, autosave.
- **Word count and reading time** under the window title.
- **Document-based**: tabs, recent files, and "Open With" in Finder all work.
- Local images next to the file are displayed; links open in your browser.

## Requirements

- macOS 14 or later
- Xcode 16 or later

## Build and run

Open `MDReader.xcodeproj` in Xcode and press Run, or build from the terminal:

```bash
xcodebuild -project MDReader.xcodeproj -scheme MDReader -configuration Release -derivedDataPath build build
```

The app is created at `build/Build/Products/Release/MDReader.app`.

To build and install into `/Applications` in one step:

```bash
./scripts/install.sh
```

Use the script rather than copying the app by hand. The app has no developer certificate, and the script signs it so that macOS treats every build as the same app; otherwise each rebuild would ask again for access to Documents, Desktop and Downloads.

The first build downloads one dependency, [swift-markdown](https://github.com/swiftlang/swift-markdown), through Swift Package Manager.

## Make it the default app for Markdown

Launch the app and choose **MDReader → Make Default Markdown App…**.

Or do it in Finder: select any `.md` file, press `⌘I`, pick MD Reader under **Open with**, and click **Change All…**.

## Project layout

```
MDReader/
  MDReaderApp.swift           App entry point (document-based scene)
  Model/
    MarkdownDocument.swift    Reading and writing files
    MarkdownRenderer.swift    Outline, statistics, front matter
    HTMLRenderer.swift        Markdown → HTML
    ReaderStyle.swift         Themes, typefaces, text size
    SystemAppearance.swift    The Mac's Light or Dark Mode
    ViewMode.swift            Read / Split / Edit
    SpeechController.swift    Read aloud
    RecentFiles.swift         Recently opened documents
    Sentences.swift           Sentence boundaries for stepping
    Summarizer.swift          Apple Intelligence summaries
  Views/
    ContentView.swift         Window layout and toolbar
    EditorView.swift          Text editor, syntax coloring, formatting actions
    PreviewView.swift         Rendered preview
    SidebarView.swift         Headings, folder files, recent files
    FloatingBars.swift        Find bar and read-aloud controls
    SummaryPopover.swift      Summary
    AppearancePopover.swift   Reading settings
    PageBackground.swift      Solid or glass page background
  Commands/AppCommands.swift  Menu commands and shortcuts
  Resources/preview.css       Preview styling
MDReaderTests/                Unit tests
Config/Info.plist             Document types the app opens
Samples/Welcome.md            A sample document
scripts/make-icon.swift       Regenerates the app icon
```

## Tests

Tests live in `MDReaderTests` and use Swift Testing. Run them with `⌘U` in Xcode or:

```bash
xcodebuild -project MDReader.xcodeproj -scheme MDReader -derivedDataPath build test
```

The folders mirror the app's: a test for `MDReader/Model/Foo.swift` goes in `MDReaderTests/Model/FooTests.swift`. New files are picked up without touching the project file.

```
MDReaderTests/Model/
  MarkdownRendererTests.swift   Whole documents: HTML, outline, stats together
  FrontMatterTests.swift        Removing the YAML block at the top
  DocumentStatsTests.swift      Words, characters, reading time
  HTMLRendererTests.swift       HTML for each Markdown element, escaping, anchors
  ReaderStyleTests.swift        Themes, palettes, CSS variables
  SummarizerTests.swift         Splitting long text into parts
  SentencesTests.swift          Sentence starts for stepping in read aloud
  RecentFilesTests.swift        Order and length of the recent list
  MarkdownDocumentTests.swift   Text encodings, file types
  ViewModeTests.swift           Read, Split, Edit
```

The views, read aloud and the Apple Intelligence model are not covered.
