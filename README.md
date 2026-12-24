# MD Reader

A small native macOS app for reading and editing Markdown files. It opens `.md` files in a clean reading view instead of sending them to Xcode or a code editor.

## Features

- **Three modes**: Read, Split (editor and live preview side by side) and Edit. Switch with `⌘1`, `⌘2`, `⌘3`.
- **Book-like reading view**: serif type in a narrow column, heading levels hung in the margin, a reading-progress line along the top.
- **Reading settings** (the `Aa` button): five themes (Paper, Sepia, Mist, Dusk, Night) or Auto to follow the system, serif, sans or mono type, and text size.
- **GitHub-flavored Markdown**: tables, task lists, strikethrough and fenced code blocks with basic syntax coloring. YAML front matter is hidden in the preview.
- **Outline sidebar**: the document's headings; click one to jump to it.
- **Editor with Markdown coloring**: bold `⌘B`, italic `⌘I`, inline code `⌘E`, strikethrough `⇧⌘X`, link `⌘K`, find `⌘F`, undo, autosave.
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

The app is created at `build/Build/Products/Release/MDReader.app`. Copy it to `/Applications` to keep it.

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
    ViewMode.swift            Read / Split / Edit
  Views/
    ContentView.swift         Window layout and toolbar
    EditorView.swift          Text editor, syntax coloring, formatting actions
    PreviewView.swift         Rendered preview
    OutlineView.swift         Headings sidebar
    AppearancePopover.swift   Reading settings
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

`MarkdownRenderer` and `HTMLRenderer` have no UI dependencies, which makes them the easiest parts to cover.
